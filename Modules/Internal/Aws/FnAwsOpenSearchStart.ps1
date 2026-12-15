#requires -version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$InstanceId,

    [Parameter(Mandatory = $true)]
    [string]$OpenSearchHost,

    [string]$Region,
    [string]$Profile,
    [int]$RemotePort = 443,
    [int]$LocalPort = 443,
    [switch]$NoBrowser
)

$ErrorActionPreference = 'Stop'

# Because we are editting the hosts file, we need admin elevation, this checks for that.
function Test-IsAdmin {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentIdentity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# This cleans up any text in the url passed in that should not be there like *_dashboards/, etc.
function Normalize-Host([string]$InputHost) {
    $value = $InputHost.Trim()
    if ($value -match '^https?://') {
        $uri = [Uri]$value
        return $uri.Host
    }

    $value = ($value -split '/')[0]
    return $value.Trim()
}

# Creates a folder where the script stores the tunnel state file and the wrapper script it generates.
function Get-StateDirectory {
    $dir = Join-Path $env:LOCALAPPDATA 'OpenSearchDashboardsTunnel'
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir | Out-Null
    }
    return $dir
}

# These 3 functions create safe filenames based on hostname provided.
function Get-SafeName([string]$Name) {
    $invalid = [IO.Path]::GetInvalidFileNameChars()
    $safe = $Name
    foreach ($char in $invalid) {
        $safe = $safe.Replace($char, '_')
    }
    return $safe.Replace(':', '_')
}

function Get-StatePath([string]$HostName) {
    $safe = Get-SafeName $HostName
    return Join-Path (Get-StateDirectory) ("$safe.json")
}

function Get-WrapperPath([string]$HostName) {
    $safe = Get-SafeName $HostName
    return Join-Path (Get-StateDirectory) ("$safe-tunnel.ps1")
}

# The script needs the 'aws' and the 'session-manager-plugin' commands to exist, 
# this will fail the script if those don't exist.
function Assert-Command([string]$CommandName, [string]$HelpText) {
    if (-not (Get-Command $CommandName -ErrorAction SilentlyContinue)) {
        throw "$CommandName was not found. $HelpText"
    }
}

# Repeatedly checks for whether the local port is listening, 
# if the tunnel doesn't open successfully, 
# this will warn you that the port never came up.
function Wait-ForPort([int]$Port, [int]$TimeoutSeconds) {
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        $client = $null
        try {
            $client = New-Object System.Net.Sockets.TcpClient
            $async = $client.BeginConnect('127.0.0.1', $Port, $null, $null)
            if ($async.AsyncWaitHandle.WaitOne(1000, $false) -and $client.Connected) {
                $client.EndConnect($async) | Out-Null
                return $true
            }
        }
        catch {
            Start-Sleep -Milliseconds 500
        }
        finally {
            if ($client) { $client.Dispose() }
        }
        Start-Sleep -Milliseconds 500
    }
    return $false
}

# This is what sets that hosts file to prevent the browser from redirecting.
function Set-HostsEntry([string]$HostName, [string]$Marker) {
    $hostsPath = Join-Path $env:windir 'System32\drivers\etc\hosts'
    $content = @()
    if (Test-Path $hostsPath) {
        $content = Get-Content -Path $hostsPath -ErrorAction Stop
    }

    $existingUserEntries = foreach ($line in $content) {
        if ($line -match '^\s*#') { continue }
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if ($line -match ('(^|\s)' + [regex]::Escape($HostName) + '(\s|$)') -and $line -notmatch [regex]::Escape($Marker)) {
            $line
        }
    }

    if ($existingUserEntries) {
        throw "Found an existing hosts-file mapping for $HostName that was not created by this script. Remove it manually or use a different hostname."
    }

    $filtered = $content | Where-Object { $_ -notmatch [regex]::Escape("$HostName`t$Marker") -and $_ -notmatch ('(^|\s)' + [regex]::Escape($HostName) + '(\s|$).*' + [regex]::Escape($Marker)) }
    $filtered += "127.0.0.1`t$HostName`t$Marker"
    Set-Content -Path $hostsPath -Value $filtered -Encoding ASCII
}

# This is what clears the cache and makes sure the updated hosts file is being used.
function Flush-Dns {
    & ipconfig /flushdns | Out-Null
}

# Checks whether there is an old saved state file for this host.
# If the state file says a previous tunnel process is still running, 
# it stops and tells you to run the stop script first.
# This prevents accidentally launching multiple tunnels for the same environment.
function Remove-StaleState([string]$StatePath) {
    if (-not (Test-Path $StatePath)) {
        return
    }

    try {
        $state = Get-Content -Path $StatePath -Raw | ConvertFrom-Json
        if ($state.TunnelProcessId) {
            $proc = Get-Process -Id $state.TunnelProcessId -ErrorAction SilentlyContinue
            if ($proc) {
                throw "A tunnel appears to already be running for $($state.OpenSearchHost). Run aws opensearch <Environment> --stop first."
            }
        }
    }
    catch {
        Write-Warning $_.Exception.Message
    }
}

# This creates a second powershell script which runs the aws ssm start-session command.
# It also keeps the tunnel window open when the session ends.
function Build-WrapperScript {
    param(
        [string]$WrapperPath,
        [string[]]$AwsArgs,
        [string]$HostName
    )

    $quotedArgs = $AwsArgs | ForEach-Object { "'" + ($_.Replace("'", "''")) + "'" }
    $content = @(
        '$ErrorActionPreference = ''Stop''' ,
        ('$Host.UI.RawUI.WindowTitle = ''OpenSearch Tunnel - ' + $HostName.Replace("'", "''") + ''''),
        ('$awsArgs = @(' + ($quotedArgs -join ', ') + ')'),
        '& aws @awsArgs',
        'Write-Host ""',
        'Write-Host "Tunnel session ended. You can close this window." -ForegroundColor Yellow',
        'Read-Host "Press Enter to close" | Out-Null'
    ) -join [Environment]::NewLine

    Set-Content -Path $WrapperPath -Value $content -Encoding UTF8
}

# If you launched the script normally, it re-launches itself as Administrator and exits the original copy.
if (-not (Test-IsAdmin)) {
    $argList = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"' + $PSCommandPath + '"'),
        '-InstanceId', ('"' + $InstanceId + '"'),
        '-OpenSearchHost', ('"' + $OpenSearchHost + '"'),
        '-RemotePort', $RemotePort,
        '-LocalPort', $LocalPort
    )

    if ($Region)  { $argList += @('-Region', ('"' + $Region + '"')) }
    if ($Profile) { $argList += @('-Profile', ('"' + $Profile + '"')) }
    if ($NoBrowser) { $argList += '-NoBrowser' }

    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList ($argList -join ' ')
    exit
}

$OpenSearchHost = Normalize-Host $OpenSearchHost

if ($LocalPort -ne 443) {
    throw 'This script expects -LocalPort 443 because the browser is redirected to the real OpenSearch hostname on HTTPS 443.'
}
if ($RemotePort -ne 443) {
    throw 'This script expects -RemotePort 443 for OpenSearch Dashboards.'
}
$marker = '# OpenSearchDashboardsTunnel'
$statePath = Get-StatePath $OpenSearchHost
$wrapperPath = Get-WrapperPath $OpenSearchHost

Assert-Command -CommandName 'aws' -HelpText 'Install AWS CLI v2 and ensure aws.exe is on PATH.'
Assert-Command -CommandName 'session-manager-plugin' -HelpText 'Install the AWS Session Manager plugin and reopen PowerShell.'

$listener = Get-NetTCPConnection -State Listen -LocalPort $LocalPort -ErrorAction SilentlyContinue
if ($listener) {
    throw "Local port $LocalPort is already in use. Free the port or choose a different -LocalPort."
}

Remove-StaleState -StatePath $statePath
Set-HostsEntry -HostName $OpenSearchHost -Marker $marker
Flush-Dns

$awsArgs = @(
    'ssm', 'start-session',
    '--target', $InstanceId,
    '--document-name', 'AWS-StartPortForwardingSessionToRemoteHost',
    '--parameters', ("host=""$OpenSearchHost"",portNumber=""$RemotePort"",localPortNumber=""$LocalPort""")
)
if ($Region)  { $awsArgs += @('--region', $Region) }
if ($Profile) { $awsArgs += @('--profile', $Profile) }

Build-WrapperScript -WrapperPath $wrapperPath -AwsArgs $awsArgs -HostName $OpenSearchHost
$proc = Start-Process -FilePath 'powershell.exe' -ArgumentList @('-NoExit', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $wrapperPath) -PassThru

$state = [ordered]@{
    OpenSearchHost  = $OpenSearchHost
    InstanceId      = $InstanceId
    Region          = $Region
    Profile         = $Profile
    RemotePort      = $RemotePort
    LocalPort       = $LocalPort
    TunnelProcessId = $proc.Id
    Marker          = $marker
    WrapperPath     = $wrapperPath
    StartedAtUtc    = (Get-Date).ToUniversalTime().ToString('o')
}
$state | ConvertTo-Json | Set-Content -Path $statePath -Encoding UTF8

if (Wait-ForPort -Port $LocalPort -TimeoutSeconds 25) {
    Write-Host "Tunnel is listening on 127.0.0.1:$LocalPort" -ForegroundColor Green
}
else {
    Write-Warning "The local port did not open within 25 seconds. Check the tunnel window for an error."
}

$url = "https://$OpenSearchHost/_dashboards/"
Write-Host "Dashboards URL: $url"
Write-Host "Tunnel state file: $statePath"

if (-not $NoBrowser) {
    Start-Process $url | Out-Null
}
