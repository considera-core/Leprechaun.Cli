# _Leprechaun-Common
# -- Dot sourced by the PowerShell Dispatch commands (list, version, integrity, instances, gui). The leading underscore keeps
# -- FnExternalBootstrapShortcuts from generating a forwarder for it, so it never lands on PATH as a command.
# -- Windows PowerShell 5.1 compatible on purpose: no ternaries, no ?? and ASCII only (5.1 reads BOM-less
# -- scripts as ANSI).
# --
# -- Provides:
# --   $LeprechaunCliRoot, $LeprechaunDataRoot, $LeprechaunBinRoot
# --   Write-LeprechaunInfo/Warn/Fail      LeprechaunCLI:<Name>[I|W|E]: lines like FnEtcLog*
# --   Read-LeprechaunCsv                  Import-Csv that skips # comment rows, like the batch readers (eol=#)
# --   Get-LeprechaunOrganizations/Suites/Projects/ModuleDefinitions
# --   Resolve-LeprechaunPath              drive relative data paths (/Environments/...) to absolute ones
# --   ConvertTo-LeprechaunLongPath        a full path with 8.3 short segments (ZACHAR~1.CHA) expanded
# --   Get-LeprechaunSuitePath             the Leprechaun suite folder (<drive>\Environments\Considera\Dev\Leprechaun)
# --   Get-LeprechaunSuiteDataPath         where the lpre organization and suite data put that folder
# --   Get-LeprechaunRepos                 the Leprechaun repos (Cli, Bff, Gui, Proxy) and where they belong
# --   Find-LeprechaunRepoPaths            where each repo actually is on disk
# --   Invoke-LeprechaunGit                git that never throws, with its exit code and output
# --   ConvertTo-LeprechaunVersion         parses a release tag (1.2.3 or 1.2.3-N.BRANCH, v prefix allowed)
# --   Test-LeprechaunListening            whether something listens on a local port
# --   Get-LeprechaunRepoState             location, clean or dirty, and behind or ahead of a repo
# --   Test-LeprechaunInstance             whether a folder is a Leprechaun instance
# --   Get-LeprechaunInstancePaths         every instance on this machine (searches the fixed drives)
# --   Get-LeprechaunConfiguredRoot        the RootRepoPath of an instance's own Config\Lazy.config
# --   Get-LeprechaunInstanceInfo          an instance's type (BASE or FORK), identifier, origin and expected path
# --   Get-LeprechaunActiveInstance        the instance the bin forwarders route to
# --   Start-LeprechaunDetached            runs a script in a new window once the current command has exited

$LeprechaunCliRoot = Split-Path -Parent $PSScriptRoot
$LeprechaunDataRoot = Join-Path $LeprechaunCliRoot "Data"
# Same install root as Leprechaun-Install, FnExternalBootstrapShortcuts and the cache functions.
$LeprechaunBinRoot = "C:\.leprechaun\Leprechaun.Cli\bin"
# The base (upstream) Leprechaun.Cli every fork comes from; LazyPolyRepoExpress is its old name, which GitHub
# still redirects, so older forks' upstream remotes may use it.
$LeprechaunBaseRepo = "considera-core/Leprechaun.Cli"
$LeprechaunBaseUrl = "https://github.com/$LeprechaunBaseRepo.git"
$LeprechaunBaseBranch = "master"
# The Leprechaun suite folder (drive relative, see Resolve-LeprechaunPath). The base Leprechaun.Cli and the Bff,
# Gui and Proxy always live here, whichever instance is running; only forks may live elsewhere (wherever their
# Config\Lazy.config RootRepoPath says).
$LeprechaunOrgRoot = "/Environments/Considera/Dev"
$LeprechaunSuiteRoot = "Leprechaun"

# Whether a remote url (https or ssh) is the base repo.
function Test-LeprechaunBaseRemote([string] $Url)
{
    $Url -match '(?i)[/:]considera-core/(Leprechaun\.Cli|LazyPolyRepoExpress)(\.git)?/?$'
}

$script:LeprechaunLogName = "Leprechaun"
function Set-LeprechaunLogName([string] $Name) { $script:LeprechaunLogName = $Name }
function Write-LeprechaunInfo([string] $Message) { Write-Host "LeprechaunCLI:$($script:LeprechaunLogName)[I]: $Message" }
function Write-LeprechaunWarn([string] $Message) { Write-Host "LeprechaunCLI:$($script:LeprechaunLogName)[W]: $Message" -ForegroundColor Yellow }
function Write-LeprechaunFail([string] $Message) { Write-Host "LeprechaunCLI:$($script:LeprechaunLogName)[E]: $Message" -ForegroundColor Red }

# DATA

function Read-LeprechaunCsv([string] $Path)
{
    if (-not (Test-Path -LiteralPath $Path)) { return @() }
    @(Import-Csv -LiteralPath $Path | Where-Object {
        $first = @($_.PSObject.Properties)[0].Value
        $first -and -not $first.StartsWith("#")
    })
}

function Get-LeprechaunOrganizations
{
    Read-LeprechaunCsv (Join-Path $LeprechaunDataRoot "Organizations.csv") | ForEach-Object {
        [pscustomobject]@{
            Id          = $_.OrganizationCommandIdentifier
            Identifier  = $_.OrganizationFriendlyIdentifier
            Name        = $_.OrganizationFriendlyName
            Description = $_.OrganizationDescription
            RootPath    = $_.OrganizationRootPath
        }
    }
}

function Get-LeprechaunSuites($Organization)
{
    $path = Join-Path $LeprechaunDataRoot "Organizations\$($Organization.Identifier)\Suites.csv"
    Read-LeprechaunCsv $path | ForEach-Object {
        [pscustomobject]@{
            OrgId       = $Organization.Id
            Id          = $_.SuiteCommandIdentifier
            Identifier  = $_.SuiteFriendlyIdentifier
            Name        = $_.SuiteFriendlyName
            Description = $_.SuiteDescription
            RootPath    = $_.SuiteRootPath
            Active      = ($_.Active -eq "true")
            Path        = Resolve-LeprechaunPath $Organization.RootPath $_.SuiteRootPath
        }
    }
}

function Get-LeprechaunProjects($Organization, $Suite)
{
    $path = Join-Path $LeprechaunDataRoot "Organizations\$($Organization.Identifier)\$($Suite.Identifier)\Projects.csv"
    Read-LeprechaunCsv $path | ForEach-Object {
        [pscustomobject]@{
            OrgId       = $Organization.Id
            SuiteId     = $Suite.Id
            Id          = $_.ProjectIdentifier
            Identifier  = $_.ProjectFriendlyIdentifier
            Framework   = $_.ProjectFrameworkIdentifier
            Name        = $_.ProjectFriendlyName
            Type        = $_.ProjectType
            Description = $_.ProjectDescription
            RootPath    = $_.ProjectRootPath
            HomeBranch  = $_.ProjectHomeBranch
            IsExternal  = ($_.IsExternal -eq "true")
            Path        = Resolve-LeprechaunPath $Organization.RootPath $Suite.RootPath $_.ProjectRootPath
        }
    }
}

function Get-LeprechaunModuleDefinitions($Organization, $Suite)
{
    $path = Join-Path $LeprechaunDataRoot "Organizations\$($Organization.Identifier)\$($Suite.Identifier)\Modules.Definitions.csv"
    Read-LeprechaunCsv $path | ForEach-Object {
        [pscustomobject]@{ ProjectId = $_.ProjectIdentifier; ModuleId = $_.ModuleIdentifier }
    }
}

# Joins data path segments like FnEtcResolveProjectPath does. A root without a drive (/Environments/...) is
# drive relative there, so it resolves against the drive this CLI lives on.
function Resolve-LeprechaunPath
{
    $segments = @($args | Where-Object { $_ -and $_ -ne "NULL" } | ForEach-Object { ($_ -replace "/", "\").Trim("\") })
    if ($segments.Count -eq 0) { return $null }
    $path = $segments -join "\"
    if ($path -notmatch "^[A-Za-z]:") { $path = (Split-Path -Qualifier $LeprechaunCliRoot) + "\" + $path }
    $path
}

# The full path with every 8.3 short segment (ZACHAR~1.CHA) expanded, so it compares equal to the found paths.
# Listing a parent with a segment as the filter returns its long name, since Windows matches short names too.
function ConvertTo-LeprechaunLongPath([string] $Path)
{
    $full = [IO.Path]::GetFullPath($Path).TrimEnd("\")
    if (-not (Test-Path -LiteralPath $full)) { return $full }
    # Also normalizes casing (c:\tylerdev -> C:\TylerDev) to how the folders are actually named.
    $root = [IO.Path]::GetPathRoot($full)
    $long = $root.TrimEnd("\").ToUpperInvariant()
    foreach ($segment in $full.Substring($root.Length).Split("\"))
    {
        $match = Get-ChildItem -LiteralPath ($long + "\") -Filter $segment -Force -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($match) { $long += "\" + $match.Name } else { $long += "\" + $segment }
    }
    $long
}

# REPOS

# The Leprechaun suite folder, <drive>\Environments\Considera\Dev\Leprechaun.
function Get-LeprechaunSuitePath
{
    Resolve-LeprechaunPath $LeprechaunOrgRoot $LeprechaunSuiteRoot
}

# Where the lpre organization and suite data (what FnAppLaunch launches from) put the Leprechaun suite, or $null
# when the data has no lpre suite yet. It should be Get-LeprechaunSuitePath.
function Get-LeprechaunSuiteDataPath
{
    $org = Get-LeprechaunOrganizations | Where-Object { $_.Id -eq "lpre" } | Select-Object -First 1
    if (-not $org) { return $null }
    $suite = Get-LeprechaunSuites $org | Where-Object { $_.Id -eq "lpre" } | Select-Object -First 1
    if (-not $suite) { return $null }
    $suite.Path
}

# The Leprechaun repos, with the projects read from the lpre organization and suite data (see Leprechaun-Gui,
# which bootstraps it) and the same values as a fallback, so this works before the data exists. They are always
# expected in the suite folder (Get-LeprechaunSuitePath), even when the data says otherwise. Each has:
#   Id, Name (repo and directory name), HomeBranch, ExpectedPath, Port (apps only), Url (clone url)
function Get-LeprechaunRepos
{
    $suitePath = Get-LeprechaunSuitePath
    $projects = @(
        [pscustomobject]@{ Id = "bff"; Identifier = "Leprechaun.Bff"; RootPath = "Leprechaun.Bff"; HomeBranch = "main" },
        [pscustomobject]@{ Id = "gui"; Identifier = "Leprechaun.Gui"; RootPath = "Leprechaun.Gui"; HomeBranch = "master" },
        [pscustomobject]@{ Id = "proxy"; Identifier = "Leprechaun.Proxy"; RootPath = "Leprechaun.Proxy"; HomeBranch = "master" }
    )

    $org = Get-LeprechaunOrganizations | Where-Object { $_.Id -eq "lpre" } | Select-Object -First 1
    $suite = $null
    if ($org) { $suite = Get-LeprechaunSuites $org | Where-Object { $_.Id -eq "lpre" } | Select-Object -First 1 }
    if ($suite)
    {
        $fromData = @(Get-LeprechaunProjects $org $suite)
        if ($fromData.Count -gt 0) { $projects = $fromData }
    }

    # Launch ports, same as Leprechaun-Gui.
    $ports = @{ proxy = 4443; bff = 5500; gui = 4213 }

    # Sibling repos are cloned from the same owner as this CLI (considera-core unless this is a fork).
    $baseUrl = "https://github.com/considera-core"
    $cliUrl = (Invoke-LeprechaunGit $LeprechaunCliRoot @("remote", "get-url", "origin")).Text
    if ($cliUrl -match "^(?<base>.+)[/:]Leprechaun\.Cli(\.git)?$") { $baseUrl = $Matches.base }

    $repos = @([pscustomobject]@{
        Id           = "cli"
        Name         = "Leprechaun.Cli"
        HomeBranch   = "master"
        ExpectedPath = Join-Path $suitePath "Leprechaun.Cli"
        Port         = $null
        Url          = "$baseUrl/Leprechaun.Cli.git"
    })
    foreach ($project in $projects)
    {
        $port = $null
        if ($ports.ContainsKey($project.Id)) { $port = $ports[$project.Id] }
        $repos += [pscustomobject]@{
            Id           = $project.Id
            Name         = $project.Identifier
            HomeBranch   = $project.HomeBranch
            ExpectedPath = Resolve-LeprechaunPath $suitePath $project.RootPath
            Port         = $port
            Url          = "$baseUrl/$($project.Identifier).git"
        }
    }
    @($repos | Sort-Object Name)
}

function Test-LeprechaunGitRepo([string] $Path)
{
    $Path -and (Test-Path -LiteralPath (Join-Path $Path ".git"))
}

# Returns a hashtable of repo Id -> the path it actually lives at ($null when it was not found). The CLI is
# always the copy running this script. The others are looked for at their expected path, next to the CLI, then
# by name under <drive>\Environments (a few levels deep, skipping node_modules and the like).
function Find-LeprechaunRepoPaths($Repos)
{
    $found = @{}
    $pending = @()
    foreach ($repo in $Repos)
    {
        if ($repo.Id -eq "cli") { $found[$repo.Id] = $LeprechaunCliRoot; continue }
        $sibling = Join-Path (Split-Path -Parent $LeprechaunCliRoot) $repo.Name
        if (Test-LeprechaunGitRepo $repo.ExpectedPath) { $found[$repo.Id] = $repo.ExpectedPath }
        elseif (Test-LeprechaunGitRepo $sibling) { $found[$repo.Id] = $sibling }
        else { $found[$repo.Id] = $null; $pending += $repo }
    }
    if ($pending.Count -eq 0) { return $found }

    $searchRoot = (Split-Path -Qualifier $LeprechaunCliRoot) + "\Environments"
    if (-not (Test-Path -LiteralPath $searchRoot)) { return $found }

    $skip = @("node_modules", "bin", "obj", "dist", "packages", "vendor")
    $queue = New-Object System.Collections.Queue
    $queue.Enqueue(@($searchRoot, 0))
    while ($queue.Count -gt 0 -and @($pending | Where-Object { -not $found[$_.Id] }).Count -gt 0)
    {
        $entry = $queue.Dequeue()
        $children = @(Get-ChildItem -LiteralPath $entry[0] -Directory -Force -ErrorAction SilentlyContinue)
        foreach ($child in $children)
        {
            if ($child.Name.StartsWith(".") -or $skip -contains $child.Name) { continue }
            $match = $pending | Where-Object { $_.Name -eq $child.Name -and -not $found[$_.Id] } | Select-Object -First 1
            if ($match -and (Test-LeprechaunGitRepo $child.FullName)) { $found[$match.Id] = $child.FullName; continue }
            # A git repo is a leaf: the Leprechaun repos are never nested in another one.
            if ($entry[1] -lt 4 -and -not (Test-LeprechaunGitRepo $child.FullName)) { $queue.Enqueue(@($child.FullName, $entry[1] + 1)) }
        }
    }
    $found
}

# GIT

# Runs git in $Path and never throws: Windows PowerShell 5.1 turns native stderr into errors, which Stop would
# make terminating. Never prompts for credentials. Returns ExitCode, Lines and Text (Lines joined, trimmed).
function Invoke-LeprechaunGit([string] $Path, [string[]] $Arguments)
{
    $ErrorActionPreference = "Continue"
    $previousPrompt = $env:GIT_TERMINAL_PROMPT
    $env:GIT_TERMINAL_PROMPT = "0"
    try
    {
        if ($Path) { $lines = @(& git -C $Path @Arguments 2>$null) } else { $lines = @(& git @Arguments 2>$null) }
        $code = $LASTEXITCODE
    }
    catch
    {
        $lines = @()
        $code = 1
    }
    finally
    {
        $env:GIT_TERMINAL_PROMPT = $previousPrompt
    }
    $lines = @($lines | ForEach-Object { "$_" })
    [pscustomobject]@{ ExitCode = $code; Lines = $lines; Text = ($lines -join "`n").Trim() }
}

# VERSIONS

# Tags follow release/release.cjs: 1.2.3 on master, 1.2.3-N.BRANCH on other branches; older tags may have a v.
function ConvertTo-LeprechaunVersion([string] $Tag)
{
    if ($Tag -notmatch '^v?(\d+)\.(\d+)\.(\d+)(?:-(.+))?$') { return $null }
    $pre = $Matches[4]
    $n = 0
    if ($pre -match '^(\d+)\.') { $n = [int] $Matches[1] }
    [pscustomobject]@{
        Tag      = $Tag
        Core     = [version] ("{0}.{1}.{2}" -f $Matches[1], $Matches[2], $Matches[3])
        Pre      = $pre
        N        = $n
        IsStable = -not $pre
    }
}

# The newest stable version among tags, or $null.
function Select-LeprechaunLatestVersion([string[]] $Tags)
{
    @($Tags | ForEach-Object { ConvertTo-LeprechaunVersion $_ } | Where-Object { $_ -and $_.IsStable } |
        Sort-Object Core -Descending) | Select-Object -First 1
}

function Test-LeprechaunListening([int] $Port)
{
    [bool](Get-NetTCPConnection -State Listen -LocalPort $Port -ErrorAction SilentlyContinue)
}

# The git state of a repo for integrity checks. Location is Ok at $ExpectedPath, Misplaced elsewhere and Missing
# without a $Path. With $Fetch, fetches origin first so Sync sees incoming changes.
#   Name, Location, Branch, Tree, Sync, Path, Changes, Behind, Ahead, Remote
function Get-LeprechaunRepoState([string] $Name, [string] $ExpectedPath, [string] $Path, [bool] $Fetch)
{
    $state = [pscustomobject]@{
        Repo     = $Name
        Location = "Ok"
        Branch   = "-"
        Tree     = "-"
        Sync     = "-"
        Path     = "-"
        Changes  = 0
        Behind   = 0
        Ahead    = 0
        Remote   = ""
    }
    if (-not $Path) { $state.Location = "Missing"; return $state }

    $state.Path = $Path
    if ($Path.TrimEnd("\") -ne $ExpectedPath.TrimEnd("\")) { $state.Location = "Misplaced" }
    if (-not (Test-LeprechaunGitRepo $Path)) { $state.Tree = "Not a git repo"; return $state }

    $state.Branch = (Invoke-LeprechaunGit $Path @("rev-parse", "--abbrev-ref", "HEAD")).Text
    $state.Remote = (Invoke-LeprechaunGit $Path @("remote", "get-url", "origin")).Text
    $state.Changes = @((Invoke-LeprechaunGit $Path @("status", "--porcelain")).Lines | Where-Object { $_ }).Count
    if ($state.Changes -eq 0) { $state.Tree = "Clean" } else { $state.Tree = "Dirty ($($state.Changes))" }

    if ($Fetch -and (Invoke-LeprechaunGit $Path @("fetch", "--quiet", "--prune", "--tags", "origin")).ExitCode -ne 0)
    {
        $state.Sync = "Fetch failed"
        return $state
    }
    $counts = Invoke-LeprechaunGit $Path @("rev-list", "--left-right", "--count", "HEAD...@{u}")
    if ($counts.ExitCode -ne 0) { $state.Sync = "No upstream"; return $state }
    $ahead, $behind = $counts.Text -split "\s+"
    $state.Ahead = [int] $ahead
    $state.Behind = [int] $behind
    if ($state.Ahead -gt 0 -and $state.Behind -gt 0) { $state.Sync = "Diverged (+$ahead -$behind)" }
    elseif ($state.Behind -gt 0) { $state.Sync = "Behind $behind" }
    elseif ($state.Ahead -gt 0) { $state.Sync = "Ahead $ahead" }
    else { $state.Sync = "Up to date" }
    $state
}

# INSTANCES

# An instance is a folder holding Dispatch\Leprechaun.bat and Modules\External\Bootstrap\FnExternalBootstrapShortcuts.bat.
function Test-LeprechaunInstance([string] $Path)
{
    $Path -and [IO.File]::Exists((Join-Path $Path "Dispatch\Leprechaun.bat")) -and
        [IO.File]::Exists((Join-Path $Path "Modules\External\Bootstrap\FnExternalBootstrapShortcuts.bat"))
}

# Breadth first search of $Roots up to $MaxDepth levels, skipping system folders, AppData, node_modules and the
# like, and never descending into a git repo or an instance.
function Find-LeprechaunInstances([string[]] $Roots, [int] $MaxDepth)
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
            if (Test-LeprechaunInstance $child.FullName) { $found += $child.FullName; continue }
            if (Test-LeprechaunGitRepo $child.FullName) { continue }
            if ($entry[1] + 1 -lt $MaxDepth) { $queue.Enqueue(@($child.FullName, $entry[1] + 1)) }
        }
    }
    $found
}

# Every instance on this machine, as sorted long paths: every fixed drive searched 5 levels deep, plus $ExtraRoots,
# plus the running and active instances (always included, even outside the searched depth).
function Get-LeprechaunInstancePaths([string[]] $ExtraRoots)
{
    $drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq "Fixed" -and $_.IsReady } | ForEach-Object { $_.RootDirectory.FullName })
    $also = ""
    if ($ExtraRoots) { $also = " and " + ($ExtraRoots -join ", ") }
    Write-LeprechaunInfo "Seeking Leprechaun instances on $($drives -join ', ')$also"
    $candidates = @($LeprechaunCliRoot) + @(Find-LeprechaunInstances (@($drives) + @($ExtraRoots | Where-Object { $_ })) 5)
    $active = Get-LeprechaunActiveInstance
    if ($active) { $candidates += $active }

    $seen = @{}
    $paths = @()
    foreach ($candidate in $candidates)
    {
        if (-not (Test-LeprechaunInstance $candidate)) { continue }
        $full = ConvertTo-LeprechaunLongPath $candidate
        if ($seen.ContainsKey($full.ToLowerInvariant())) { continue }
        $seen[$full.ToLowerInvariant()] = $true
        $paths += $full
    }
    @($paths | Sort-Object)
}

# Base.Leprechaun.Cli for the base, <Nickname>.Leprechaun.Cli for a fork: the repo name (or folder name without an
# origin) minus Leprechaun.Cli (or Leprechaun-Cli), LazyPolyRepoExpress and lpre, e.g.
# Vanguard-LazyPolyRepoExpress -> Vanguard, eagle-vanguard-leprechaun-cli -> eagle-vanguard.
function Get-LeprechaunInstanceIdentifier([string] $Type, [string] $RepoName)
{
    if ($Type -eq "BASE") { return "Base.Leprechaun.Cli" }
    $nickname = ($RepoName -replace '(?i)leprechaun[.\-_ ]?cli|lazypolyrepoexpress|lpre', '').Trim("-", ".", "_", " ")
    if (-not $nickname) { $nickname = "Fork" }
    "$nickname.Leprechaun.Cli"
}

# The RootRepoPath an instance's own Config\Lazy.config names (as a long path), or $null when it has none.
function Get-LeprechaunConfiguredRoot([string] $Path)
{
    $config = Join-Path $Path "Config\Lazy.config"
    if (-not (Test-Path -LiteralPath $config)) { return $null }
    $line = Get-Content -LiteralPath $config | Where-Object { $_ -match '^\s*RootRepoPath\s*=' } | Select-Object -First 1
    if (-not $line) { return $null }
    $value = ($line -replace '^\s*RootRepoPath\s*=', '').Trim().Trim('"')
    if (-not $value) { return $null }
    ConvertTo-LeprechaunLongPath $value
}

# What an instance is and where it belongs. The base lives in the Leprechaun suite folder next to Bff, Gui and
# Proxy, at <suite>\Leprechaun.Cli. A fork can live anywhere, as long as it is where the RootRepoPath of its own
# Config\Lazy.config says; without one, wherever it is counts as its place.
#   Path, Type (BASE or FORK), Identifier, Remote, Origin (owner/name, or the remote, or -), ExpectedPath,
#   ExpectedFrom (suite or Config\Lazy.config, for messages)
function Get-LeprechaunInstanceInfo([string] $Path)
{
    $remote = ""
    if (Test-LeprechaunGitRepo $Path) { $remote = (Invoke-LeprechaunGit $Path @("remote", "get-url", "origin")).Text }
    $origin = "-"
    if ($remote -match '[/:](?<repo>[^/:]+/[^/]+?)(\.git)?/?$') { $origin = $Matches.repo }
    elseif ($remote) { $origin = $remote }

    # BASE is a clone of considera-core/Leprechaun.Cli itself; anything else is a FORK of it.
    $type = "FORK"
    if (Test-LeprechaunBaseRemote $remote) { $type = "BASE" }
    $repoName = Split-Path -Leaf $Path
    if ($origin -match '/(?<name>[^/]+)$') { $repoName = $Matches.name }
    $identifier = Get-LeprechaunInstanceIdentifier $type $repoName

    $expected = Join-Path (Get-LeprechaunSuitePath) "Leprechaun.Cli"
    $expectedFrom = "suite"
    if ($type -eq "FORK")
    {
        $expected = Get-LeprechaunConfiguredRoot $Path
        $expectedFrom = "Config\Lazy.config"
        if (-not $expected) { $expected = $Path; $expectedFrom = "its own folder (no Config\Lazy.config RootRepoPath)" }
    }

    [pscustomobject]@{
        Path         = $Path
        Type         = $type
        Identifier   = $identifier
        Remote       = $remote
        Origin       = $origin
        ExpectedPath = $expected
        ExpectedFrom = $expectedFrom
    }
}

# The instance the bin forwarders route to (the folder holding its Dispatch), from the target named on line 1 of
# bin\Leprechaun.bat, or $null before a build.
function Get-LeprechaunActiveInstance
{
    $forwarder = Join-Path $LeprechaunBinRoot "Leprechaun.bat"
    if (-not (Test-Path -LiteralPath $forwarder)) { return $null }
    $first = Get-Content -LiteralPath $forwarder -TotalCount 1
    if ($first -match '->\s*(?<target>.+)\\Dispatch\\Leprechaun\.bat\s*$') { return $Matches.target.Trim() }
    $null
}

# Runs $Script in a new PowerShell window a few seconds from now, started outside every instance folder. Used for
# work that rewrites or moves what the running command is made of (the bin forwarders, the CLI folder): cmd still
# reads the rest of the forwarder and Dispatch batch files after this script returns, so they must not change
# underneath it. The window waits for Enter before it closes, so its output can be read.
function Start-LeprechaunDetached([string] $Title, [string] $Script)
{
    $title = $Title -replace "'", "''"
    $wrapped = "`$Host.UI.RawUI.WindowTitle = '$title'`nStart-Sleep -Seconds 3`n$Script`nRead-Host 'Press Enter to close'"
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($wrapped))
    Start-Process powershell -WorkingDirectory $env:USERPROFILE -ArgumentList "-NoProfile", "-ExecutionPolicy", "Bypass", "-EncodedCommand", $encoded
}
