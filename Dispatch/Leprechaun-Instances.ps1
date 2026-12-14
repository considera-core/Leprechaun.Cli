[OutputType([void])]
param
(
    # leprechaun instances [--detailed] [--pick [<Number|Path>]] [--root <Path>] [--offline] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Instances
# leprechaun instances [--detailed] [--pick [<Number|Path>]] [--root <Path>] [--offline]
# -- Seeks every Leprechaun instance on this machine (Leprechaun.Cli clones and forks, whatever their folder is
# -- called) and lists them. This is the only command that searches for instances; every other command runs
# -- from the base instance, the one the bin forwarders route to (marked Active).
# -- An instance is a folder holding Dispatch\Leprechaun.bat and Modules\External\Bootstrap\
# -- FnExternalBootstrapShortcuts.bat. Every fixed drive is searched up to 5 levels deep, skipping system folders,
# -- AppData, node_modules and the like, and never descending into a git repo or an instance.
# -- Columns:
# --   Version     newest release tag reachable from its checkout (see release/release.cjs)
# --   Integrity   Ok, or what is off: Misplaced (not at <drive>\Environments\Considera\Dev\Leprechaun\Leprechaun.Cli),
# --               Dirty (N), Behind N, Ahead N, Diverged, No upstream, Not a git repo
# --   Orgs, Suites, Projects   rows in its Data
# --   --detailed also counts its internal and external modules (folders under Modules\Internal and
# --   Modules\External) and commands (distinct .bat and .ps1 names under them, _ prefixed ones excluded)
# -- Flags:
# -- Each instance prints as its own block, one field per line.
# --   --detailed       adds the module and command counts
# --   --pick [<N|P>]   reinstalls from instance number N (or path P), making it the base: its Leprechaun-Install
# --                    rebuilds the bin forwarders to route every leprechaun command to it. Asks for the number
# --                    when none is given. Runs in a new window once this command has exited, since it rewrites
# --                    the forwarders this command is running through.
# --   --root <Path>    also search this folder (repeatable)
# --   --offline        do not fetch, so Behind is as of the last fetch

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Instances"

function Show-Usage
{
    Write-Host "Usage: leprechaun instances [--detailed] [--pick [<Number|Path>]] [--root <Path>] [--offline]"
    Write-Host "  --detailed       also count internal and external modules and commands"
    Write-Host "  --pick [<N|P>]   reinstall from instance N (or path P) so every leprechaun command routes to it"
    Write-Host "  --root <Path>    also search this folder (repeatable)"
    Write-Host "  --offline        do not fetch before checking for incoming changes"
}

# ARGUMENTS
$detailed = $false
$pick = $false
$pickValue = $null
$offline = $false
$extraRoots = @()
for ($i = 0; $i -lt $Arguments.Count; $i++)
{
    $argument = $Arguments[$i]
    if (-not $argument) { continue }
    $next = $null
    if ($i + 1 -lt $Arguments.Count) { $next = $Arguments[$i + 1] }
    switch -Regex ($argument)
    {
        '^(--help|-h|/\?)$' { Show-Usage; exit 0 }
        '^--detailed$' { $detailed = $true; continue }
        '^--offline$' { $offline = $true; continue }
        '^--pick$' {
            $pick = $true
            if ($next -and -not $next.StartsWith("--")) { $pickValue = $next; $i++ }
            continue
        }
        '^--root$' {
            if (-not $next -or $next.StartsWith("--")) { Write-LeprechaunFail "--root needs a path"; exit 1 }
            if (-not (Test-Path -LiteralPath $next -PathType Container)) { Write-LeprechaunFail "--root $next does not exist"; exit 1 }
            $extraRoots += (Resolve-Path -LiteralPath $next).ProviderPath
            $i++
            continue
        }
        default {
            Write-LeprechaunFail "Unknown argument '$argument'. Run leprechaun instances --help"
            exit 1
        }
    }
}

# SEEK

function Test-Instance([string] $Path)
{
    [IO.File]::Exists((Join-Path $Path "Dispatch\Leprechaun.bat")) -and
        [IO.File]::Exists((Join-Path $Path "Modules\External\Bootstrap\FnExternalBootstrapShortcuts.bat"))
}

function Find-Instances([string[]] $Roots, [int] $MaxDepth)
{
    $skip = @("Windows", "Program Files", "Program Files (x86)", "ProgramData", "System Volume Information", "Recovery",
        "PerfLogs", "MSOCache", "AppData", "node_modules", "bin", "obj", "dist", "packages", "vendor")
    $found = @()
    $queue = New-Object System.Collections.Queue
    foreach ($root in $Roots) { $queue.Enqueue(@($root, 0)) }
    while ($queue.Count -gt 0)
    {
        $entry = $queue.Dequeue()
        try { $children = @((New-Object IO.DirectoryInfo $entry[0]).GetDirectories()) } catch { continue }
        foreach ($child in $children)
        {
            # Junctions (like the legacy "Application Data" ones) would loop or double count.
            if ($child.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            if ($child.Name.StartsWith(".") -or $child.Name.StartsWith('$') -or $skip -contains $child.Name) { continue }
            if (Test-Instance $child.FullName) { $found += $child.FullName; continue }
            if (Test-LeprechaunGitRepo $child.FullName) { continue }
            if ($entry[1] + 1 -lt $MaxDepth) { $queue.Enqueue(@($child.FullName, $entry[1] + 1)) }
        }
    }
    $found
}

$active = Get-LeprechaunActiveInstance
$drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq "Fixed" -and $_.IsReady } | ForEach-Object { $_.RootDirectory.FullName })
Write-LeprechaunInfo "Seeking Leprechaun instances on $($drives -join ', ')$(if ($extraRoots) { ' and ' + ($extraRoots -join ', ') })"

# Known instances are always included, even outside the searched depth.
$candidates = @($LeprechaunCliRoot) + @(Find-Instances ($drives + $extraRoots) 5)
if ($active) { $candidates += $active }
$seen = @{}
$instancePaths = @()
foreach ($candidate in $candidates)
{
    if (-not $candidate -or -not (Test-Instance $candidate)) { continue }
    $full = [IO.Path]::GetFullPath($candidate).TrimEnd("\")
    if ($seen.ContainsKey($full.ToLowerInvariant())) { continue }
    $seen[$full.ToLowerInvariant()] = $true
    $instancePaths += $full
}
$instancePaths = @($instancePaths | Sort-Object)

# DESCRIBE

function Measure-Rows([string[]] $Files)
{
    $count = 0
    foreach ($file in $Files) { $count += @(Read-LeprechaunCsv $file).Count }
    $count
}

# Modules are the folders directly under Modules\<Scope>; commands are the distinct script names under them.
function Measure-Modules([string] $Path)
{
    if (-not (Test-Path -LiteralPath $Path)) { return [pscustomobject]@{ Modules = 0; Commands = 0 } }
    $modules = @(Get-ChildItem -LiteralPath $Path -Directory | Where-Object { -not $_.Name.StartsWith("_") })
    $commands = @(Get-ChildItem -LiteralPath $Path -Recurse -File -Include "*.bat", "*.ps1" |
        Where-Object { -not $_.Name.StartsWith("_") } | ForEach-Object { $_.BaseName.ToLowerInvariant() } | Sort-Object -Unique)
    [pscustomobject]@{ Modules = $modules.Count; Commands = $commands.Count }
}

$expectedCli = (Get-LeprechaunRepos | Where-Object { $_.Id -eq "cli" }).ExpectedPath
if (-not $offline) { Write-LeprechaunInfo "Fetching $($instancePaths.Count) instance(s) to check for incoming changes" }

$number = 0
$instances = foreach ($path in $instancePaths)
{
    $number++
    $state = Get-LeprechaunRepoState "" $expectedCli $path (-not $offline)

    $version = "-"
    if (Test-LeprechaunGitRepo $path)
    {
        $described = Invoke-LeprechaunGit $path @("describe", "--tags", "--abbrev=0")
        if ($described.ExitCode -eq 0) { $version = $described.Text }
    }

    $issues = @()
    if ($state.Location -ne "Ok") { $issues += $state.Location }
    if ($state.Tree -ne "Clean") { $issues += $state.Tree }
    if ($state.Sync -notin @("Up to date", "-")) { $issues += $state.Sync }
    $integrity = "Ok"
    if ($issues.Count -gt 0) { $integrity = $issues -join ", " }

    $origin = "-"
    if ($state.Remote -match '[/:](?<repo>[^/:]+/[^/]+?)(\.git)?$') { $origin = $Matches.repo }
    elseif ($state.Remote) { $origin = $state.Remote }

    $data = Join-Path $path "Data"
    $orgFolders = Join-Path $data "Organizations"
    $suiteFiles = @(Get-ChildItem -Path (Join-Path $orgFolders "*\Suites.csv") -File -ErrorAction SilentlyContinue | ForEach-Object FullName)
    $projectFiles = @(Get-ChildItem -Path (Join-Path $orgFolders "*\*\Projects.csv") -File -ErrorAction SilentlyContinue | ForEach-Object FullName)

    $isActive = $active -and $active.TrimEnd("\") -eq $path
    $instance = [ordered]@{
        "#"       = $number
        Active    = $(if ($isActive) { "*" } else { "" })
        Origin    = $origin
        Branch    = $state.Branch
        Version   = $version
        Integrity = $integrity
        Orgs      = @(Read-LeprechaunCsv (Join-Path $data "Organizations.csv")).Count
        Suites    = Measure-Rows $suiteFiles
        Projects  = Measure-Rows $projectFiles
    }
    if ($detailed)
    {
        $internal = Measure-Modules (Join-Path $path "Modules\Internal")
        $external = Measure-Modules (Join-Path $path "Modules\External")
        $instance["InternalModules"] = $internal.Modules
        $instance["InternalCommands"] = $internal.Commands
        $instance["ExternalModules"] = $external.Modules
        $instance["ExternalCommands"] = $external.Commands
    }
    $instance["Path"] = $path
    [pscustomobject]$instance
}
$instances = @($instances)

if ($instances.Count -eq 0)
{
    Write-LeprechaunWarn "No Leprechaun instances found. Use --root <Path> to search somewhere else"
    exit 1
}

Write-Host ""
$instances | Format-List | Out-String -Width 4096 | ForEach-Object { $_.Trim("`r", "`n") } | Write-Host
Write-Host ""
if ($active) { Write-LeprechaunInfo "Every leprechaun command routes to the Active (*) instance: $active" }
else { Write-LeprechaunWarn "No instance is built yet. Run leprechaun instances --pick to install one" }

if (-not $pick) { exit 0 }

# PICK
if (-not $pickValue)
{
    $pickValue = Read-Host "LeprechaunCLI:Leprechaun-Instances[?]: Reinstall from which instance? [1-$($instances.Count), Enter to cancel]"
    if (-not $pickValue) { Write-LeprechaunInfo "Nothing picked"; exit 0 }
}
$picked = $null
if ($pickValue -match '^\d+$') { $picked = $instances | Where-Object { $_."#" -eq [int] $pickValue } | Select-Object -First 1 }
else
{
    $wanted = $pickValue.TrimEnd("\")
    if (Test-Path -LiteralPath $wanted) { $wanted = (Resolve-Path -LiteralPath $wanted).ProviderPath.TrimEnd("\") }
    $picked = $instances | Where-Object { $_.Path -eq $wanted } | Select-Object -First 1
}
if (-not $picked)
{
    Write-LeprechaunFail "No instance '$pickValue'. Pick a number from the list above or an instance path"
    exit 1
}

$dispatch = Join-Path $picked.Path "Dispatch"
$installer = Join-Path $dispatch "Leprechaun-Install.ps1"
if (-not (Test-Path -LiteralPath $installer))
{
    # Older forks may predate Leprechaun-Install; a build still reroutes the forwarders.
    $installer = Join-Path $dispatch "Leprechaun-Build.ps1"
    if (-not (Test-Path -LiteralPath $installer))
    {
        Write-LeprechaunFail "$($picked.Path) has neither Dispatch\Leprechaun-Install.ps1 nor Leprechaun-Build.ps1"
        exit 1
    }
}
if ($picked.Integrity -ne "Ok") { Write-LeprechaunWarn "Instance $($picked.'#') integrity: $($picked.Integrity)" }

$installerText = $installer -replace "'", "''"
$pathText = $picked.Path -replace "'", "''"
Start-LeprechaunDetached "Leprechaun: reinstalling from $($picked.Path)" @"
Write-Host 'LeprechaunCLI:Leprechaun-Instances[I]: Reinstalling from $pathText'
& '$installerText'
Write-Host 'LeprechaunCLI:Leprechaun-Instances[I]: Every leprechaun command now routes to $pathText. Open a new terminal if leprechaun is not found'
"@
Write-LeprechaunInfo "Reinstalling from instance $($picked.'#') ($($picked.Path)) in a new window once this command exits"
exit 0
