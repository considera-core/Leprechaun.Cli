#requires -version 5.1
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$OpenSearchHost
)

$ErrorActionPreference = 'Stop'

function Test-IsAdmin {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($currentIdentity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Normalize-Host([string]$InputHost) {
    $value = $InputHost.Trim()
    if ($value -match '^https?://') {
        $uri = [Uri]$value
        return $uri.Host
    }
    $value = ($value -split '/')[0]
    return $value.Trim()
}

function Get-StateDirectory {
    $dir = Join-Path $env:LOCALAPPDATA 'OpenSearchDashboardsTunnel'
    if (-not (Test-Path $dir)) {
        New-Item -ItemType Directory -Path $dir | Out-Null
    }
    return $dir
}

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

function Remove-HostsEntry([string]$HostName, [string]$Marker) {
    $hostsPath = Join-Path $env:windir 'System32\drivers\etc\hosts'
    if (-not (Test-Path $hostsPath)) {
        return
    }

    $content = Get-Content -Path $hostsPath -ErrorAction Stop
    $filtered = $content | Where-Object {
        $_ -notmatch ('(^|\s)' + [regex]::Escape($HostName) + '(\s|$).*' + [regex]::Escape($Marker))
    }
    Set-Content -Path $hostsPath -Value $filtered -Encoding ASCII
}

function Flush-Dns {
    & ipconfig /flushdns | Out-Null
}

if (-not (Test-IsAdmin)) {
    $argList = @(
        '-NoProfile',
        '-ExecutionPolicy', 'Bypass',
        '-File', ('"' + $PSCommandPath + '"'),
        '-OpenSearchHost', ('"' + $OpenSearchHost + '"')
    )
    Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList ($argList -join ' ')
    exit
}

$OpenSearchHost = Normalize-Host $OpenSearchHost
$statePath = Get-StatePath $OpenSearchHost
$marker = '# OpenSearchDashboardsTunnel'

$state = $null
if (Test-Path $statePath) {
    $state = Get-Content -Path $statePath -Raw | ConvertFrom-Json
    if ($state.Marker) {
        $marker = [string]$state.Marker
    }
}

if ($state -and $state.TunnelProcessId) {
    cmd.exe /c "taskkill /PID $($state.TunnelProcessId) /T /F" | Out-Null
}

if ($state -and $state.WrapperPath -and (Test-Path $state.WrapperPath)) {
    Remove-Item -Path $state.WrapperPath -Force -ErrorAction SilentlyContinue
}

Remove-HostsEntry -HostName $OpenSearchHost -Marker $marker
Flush-Dns

if (Test-Path $statePath) {
    Remove-Item -Path $statePath -Force -ErrorAction SilentlyContinue
}

Write-Host "Removed hosts entry for $OpenSearchHost and attempted to stop the tunnel." -ForegroundColor Green
