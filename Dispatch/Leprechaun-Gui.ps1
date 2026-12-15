[OutputType([void])]
param
(
    # leprechaun gui [<Browser>] [--bootstrap] [--no-open] [--help]
    #   Browser: default, chrome, edge, firefox or brave (default: the system's default browser)
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Gui
# leprechaun gui [<Browser>] [--bootstrap] [--no-open]
# -- 1. Bootstraps the Leprechaun organization data when it is missing: the leprechaun organization, its
# --    leprechaun suite and that suite's gui, bff and proxy projects with their dependencies and modules.
# --    Existing rows are left alone; only missing rows (and files) are added. Reindexes when anything changed
# --    or the index does not know the suite yet.
# --    Bff, Gui and Proxy always live in <drive>\Environments\Considera\Dev\Leprechaun, wherever this CLI (a
# --    fork, say) lives, so this fails when the lpre data points anywhere else.
# -- 2. Runs Leprechaun.Proxy\Setup-LeprechaunProxy.ps1 elevated when the local.leprechaun.dev certificate or
# --    hosts entry is missing.
# -- 3. Launches Leprechaun.Proxy, Leprechaun.Bff and Leprechaun.Gui, each in its own tab through FnAppLaunch,
# --    unless something already listens on its port.
# -- 4. Waits for all three ports, then opens the GUI in a new tab of the chosen browser.
# -- Flags:
# --   --bootstrap   only step 1
# --   --no-open     skip step 4's browser
# --   --help        show usage

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Gui"

$cliRoot = $LeprechaunCliRoot
$dataRoot = $LeprechaunDataRoot
$cacheRoot = "C:\.leprechaun\Leprechaun.Cli\cache"
# Bff, Gui and Proxy always live in the Leprechaun suite folder, not next to this CLI: a fork can be anywhere.
$suitePath = Get-LeprechaunSuitePath
$proxyRoot = Join-Path $suitePath "Leprechaun.Proxy"
$hostName = "local.leprechaun.dev"
$url = "https://${hostName}:4443/leprechaun/"
$timeoutSeconds = 300

$orgId = "lpre"
$suiteId = "lpre"

# Launched in this order; the GUI last because its first build is the slowest.
$apps = @(
    [pscustomobject]@{ Id = "proxy"; Name = "Leprechaun.Proxy"; Port = 4443 },
    [pscustomobject]@{ Id = "bff"; Name = "Leprechaun.Bff"; Port = 5500 },
    [pscustomobject]@{ Id = "gui"; Name = "Leprechaun.Gui"; Port = 4213 }
)

function Write-Info([string] $Message) { Write-Host "LeprechaunCLI:Leprechaun-Gui[I]: $Message" }
function Write-Warn([string] $Message) { Write-Host "LeprechaunCLI:Leprechaun-Gui[W]: $Message" -ForegroundColor Yellow }
function Write-Fail([string] $Message) { Write-Host "LeprechaunCLI:Leprechaun-Gui[E]: $Message" -ForegroundColor Red }

# ARGUMENTS
$browser = "default"
$bootstrapOnly = $false
$noOpen = $false
foreach ($argument in $Arguments)
{
    switch -Regex ($argument)
    {
        '^(--help|-h|/\?)$' {
            Write-Host "Usage: leprechaun gui [<Browser>] [--bootstrap] [--no-open]"
            Write-Host "  Browser       default, chrome, edge, firefox or brave (default: default)"
            Write-Host "  --bootstrap   only add the missing Leprechaun organization data and reindex"
            Write-Host "  --no-open     start the apps without opening a browser"
            exit 0
        }
        '^--bootstrap$' { $bootstrapOnly = $true; continue }
        '^--no-open$' { $noOpen = $true; continue }
        '^(default|chrome|edge|msedge|firefox|brave)$' { $browser = $argument.ToLowerInvariant(); continue }
        default {
            Write-Fail "Unknown argument '$argument'. Run leprechaun gui --help"
            exit 1
        }
    }
}

# 1. BOOTSTRAP

# Adds each row whose first $KeyColumns columns match no existing row. Creates the file (and its folder) with
# $Header when it is missing. Keeps the file's line endings; a file without a final newline gets one first.
function Add-MissingCsvRows([string] $Path, [string] $Header, [string[]] $Rows, [int] $KeyColumns = 1)
{
    $keyOf = { param([string] $line) (($line -split ',')[0..($KeyColumns - 1)] -join ',').Trim().ToLowerInvariant() }

    if (-not (Test-Path $Path))
    {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Path) | Out-Null
        [IO.File]::WriteAllText($Path, ((@($Header) + $Rows) -join "`r`n") + "`r`n")
        Write-Info "Created $Path with $($Rows.Count) row(s)"
        return $true
    }

    $text = [IO.File]::ReadAllText($Path)
    $newline = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    $existing = @($text -split "`r?`n" | Select-Object -Skip 1 | Where-Object { $_.Trim() } | ForEach-Object { & $keyOf $_ })
    $missing = @($Rows | Where-Object { $existing -notcontains (& $keyOf $_) })
    if ($missing.Count -eq 0) { return $false }

    $prefix = if ($text.Length -gt 0 -and -not $text.EndsWith("`n")) { $newline } else { "" }
    [IO.File]::AppendAllText($Path, $prefix + ($missing -join $newline) + $newline)
    Write-Info "Added $($missing.Count) row(s) to $Path"
    return $true
}

$suitePath = Join-Path $dataRoot "Organizations\Leprechaun\Leprechaun"
$changes = @(
    Add-MissingCsvRows -Path (Join-Path $dataRoot "Organizations.csv") `
        -Header "OrganizationCommandIdentifier,OrganizationFriendlyIdentifier,OrganizationFriendlyName,OrganizationDescription,OrganizationRootPath" `
        -Rows @("lpre,Leprechaun,Leprechaun,Leprechaun CLI and its local apps,$LeprechaunOrgRoot")

    Add-MissingCsvRows -Path (Join-Path $dataRoot "Organizations\Leprechaun\Suites.csv") `
        -Header "SuiteCommandIdentifier,SuiteFriendlyIdentifier,SuiteFriendlyName,SuiteDescription,SuiteRootPath,Active" `
        -Rows @("lpre,Leprechaun,Leprechaun,Leprechaun GUI with its BFF and proxy,$LeprechaunSuiteRoot,true")

    Add-MissingCsvRows -Path (Join-Path $suitePath "Projects.csv") `
        -Header "ProjectIdentifier,ProjectFriendlyIdentifier,ProjectFrameworkIdentifier,ProjectFriendlyName,ProjectType,ProjectDescription,ProjectRootPath,ProjectHomeBranch,IsExternal,AwsProfile,NgLaunchScript,NgInstallScript,NgTestScript,ProjectServerRootPath,ProjectClientRootPath" `
        -Rows @(
            "gui,Leprechaun.Gui,ng,LeprechaunGui,Client,Angular GUI for Leprechaun.Cli,Leprechaun.Gui,master,false,NULL,root-run,root-install,root-test,NULL,NULL",
            "bff,Leprechaun.Bff,dotnet,LeprechaunBff,Server,ASP.NET BFF that runs Leprechaun.Cli commands for the GUI,Leprechaun.Bff,main,false,NULL,,,,NULL,NULL",
            "proxy,Leprechaun.Proxy,caddy,LeprechaunProxy,Misc,Caddy reverse proxy for local.leprechaun.dev,Leprechaun.Proxy,master,true,NULL,,,,NULL,NULL"
        )

    # Every project depends on the other two, so launching any of them with --deps starts all three.
    # FnAppLaunch --deps only goes one level deep, which keeps these cycles safe.
    Add-MissingCsvRows -Path (Join-Path $suitePath "Projects.Dependencies.csv") -KeyColumns 2 `
        -Header "ProjectIdentifier,DependencyIdentifier,CheckFirst" `
        -Rows @(
            "gui,bff,true", "gui,proxy,true",
            "bff,gui,true", "bff,proxy,true",
            "proxy,bff,true", "proxy,gui,true"
        )

    Add-MissingCsvRows -Path (Join-Path $suitePath "Modules.Definitions.csv") -KeyColumns 2 `
        -Header "ProjectIdentifier,ModuleIdentifier" `
        -Rows @(
            "gui,app", "gui,git", "gui,ide",
            "bff,app", "bff,git", "bff,ide",
            "proxy,app", "proxy,git", "proxy,ide"
        )
)

# The index is a leaf file per key (see Leprechaun-Index), so a missing project leaf means it predates this data.
$indexed = Test-Path (Join-Path $cacheRoot "ProjectId\$orgId\$suiteId\gui.value")
if ($changes -contains $true -or -not $indexed)
{
    Write-Info "Reindexing"
    & cmd /d /c "`"$PSScriptRoot\Leprechaun-Index.bat`""
    if ($LASTEXITCODE -ne 0)
    {
        Write-Fail "Leprechaun-Index failed. Fix it, then rerun leprechaun gui"
        exit 1
    }
}
else
{
    Write-Info "Leprechaun organization data is up to date"
}

# Existing rows are left alone, so one pointing the suite elsewhere (at a fork, say) would make FnAppLaunch look
# for the apps in the wrong place.
$suiteDataPath = Get-LeprechaunSuiteDataPath
if ($suiteDataPath -and $suiteDataPath.TrimEnd("\") -ne $suitePath.TrimEnd("\"))
{
    Write-Fail "$(Join-Path $dataRoot 'Organizations.csv') puts the Leprechaun suite at $suiteDataPath, but Bff, Gui and Proxy live in $suitePath. Set the lpre OrganizationRootPath to $LeprechaunOrgRoot (and the lpre SuiteRootPath to $LeprechaunSuiteRoot), then rerun leprechaun gui"
    exit 1
}

if ($bootstrapOnly) { exit 0 }

# 2. PROXY SETUP
$hostsPath = Join-Path $env:SystemRoot "System32\drivers\etc\hosts"
$hostsPattern = "^\s*127\.0\.0\.1\s+" + [regex]::Escape($hostName) + "\s*(#.*)?$"
$hasCert = (Test-Path (Join-Path $proxyRoot "$hostName.pem")) -and (Test-Path (Join-Path $proxyRoot "$hostName-key.pem"))
$hasHost = [bool](Get-Content $hostsPath | Where-Object { $_ -match $hostsPattern })
if (-not ($hasCert -and $hasHost))
{
    $setup = Join-Path $proxyRoot "Setup-LeprechaunProxy.ps1"
    $identity = [Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()
    $isElevated = $identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($isElevated)
    {
        # Already elevated: run in this console; the child inherits the elevated token, so there is no UAC prompt
        Write-Info "The $hostName certificate or hosts entry is missing; running Setup-LeprechaunProxy"
        & powershell -NoProfile -ExecutionPolicy Bypass -File $setup
        $exitCode = $LASTEXITCODE
    }
    else
    {
        Write-Info "The $hostName certificate or hosts entry is missing; running Setup-LeprechaunProxy elevated (accept the UAC prompt)"
        try
        {
            $process = Start-Process powershell -Verb RunAs -Wait -PassThru `
                -ArgumentList "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$setup`""
        }
        catch
        {
            Write-Fail "Setup-LeprechaunProxy was not run ($($_.Exception.Message)). Run $setup from an elevated prompt"
            exit 1
        }
        $exitCode = $process.ExitCode
    }
    if ($exitCode -ne 0)
    {
        Write-Fail "Setup-LeprechaunProxy failed with exit code $exitCode. Run $setup from an elevated prompt to see why"
        exit 1
    }
}

# 3. LAUNCH
function Test-Listening([int] $Port)
{
    [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

if (-not (Get-Command FnAppLaunch -ErrorAction SilentlyContinue))
{
    Write-Fail "FnAppLaunch is not on PATH. Run leprechaun build first"
    exit 1
}

foreach ($app in $apps)
{
    if (Test-Listening $app.Port)
    {
        Write-Info "$($app.Name) is already running (port $($app.Port))"
        continue
    }
    Write-Info "Launching $($app.Name) (port $($app.Port))"
    & cmd /d /c FnAppLaunch $orgId $suiteId $app.Id
    if ($LASTEXITCODE -ne 0)
    {
        Write-Fail "FnAppLaunch $orgId $suiteId $($app.Id) failed"
        exit 1
    }
}

# 4. OPEN
$deadline = (Get-Date).AddSeconds($timeoutSeconds)
foreach ($app in $apps)
{
    if (-not (Test-Listening $app.Port)) { Write-Info "Waiting for $($app.Name) on port $($app.Port)" }
    while (-not (Test-Listening $app.Port))
    {
        if ((Get-Date) -gt $deadline)
        {
            Write-Fail "$($app.Name) did not start listening on port $($app.Port) within $timeoutSeconds seconds. Check its tab"
            exit 1
        }
        Start-Sleep -Seconds 1
    }
}
Write-Info "Leprechaun is running at $url"

if ($noOpen) { exit 0 }

# Each browser opens a URL passed on its command line in a new tab of its open window.
try
{
    switch ($browser)
    {
        "default" { Start-Process $url }
        "chrome" { Start-Process chrome -ArgumentList $url }
        { $_ -in "edge", "msedge" } { Start-Process msedge -ArgumentList $url }
        "firefox" { Start-Process firefox -ArgumentList "-new-tab", $url }
        "brave" { Start-Process brave -ArgumentList $url }
    }
}
catch
{
    Write-Fail "Could not open $browser ($($_.Exception.Message)). Open $url yourself"
    exit 1
}
Write-Info "Opened $url in $browser"
exit 0
