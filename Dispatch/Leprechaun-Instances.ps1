[OutputType([void])]
param
(
    # leprechaun instances [view | active | pick [<N|P|I>] | upgrade [<N|P|I>]] [--detailed] [--root <Path>] [--offline] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Instances
# leprechaun instances [<Op>] [--detailed] [--root <Path>] [--offline]
# -- Seeks every Leprechaun instance on this machine (Leprechaun.Cli clones and forks, whatever their folder is
# -- called) and lists them. Only this command and leprechaun integrity search for instances; every other command
# -- runs from the active instance, the one the bin forwarders route to.
# -- An instance is a folder holding Dispatch\Leprechaun.bat and Modules\External\Bootstrap\
# -- FnExternalBootstrapShortcuts.bat. Every fixed drive is searched up to 5 levels deep, skipping system folders,
# -- AppData, node_modules and the like, and never descending into a git repo or an instance.
# -- Each instance prints as its own block, one field per line:
# --   Identifier  Base.Leprechaun.Cli, or <Nickname>.Leprechaun.Cli for a fork: its repo name without Leprechaun.Cli,
# --               LazyPolyRepoExpress or lpre (Vanguard-LazyPolyRepoExpress -> Vanguard.Leprechaun.Cli)
# --   Type        BASE for a clone of considera-core/Leprechaun.Cli (or its old name LazyPolyRepoExpress), else FORK
# --   Active      YES for the instance the bin forwarders route to, else NO
# --   Version     newest release tag reachable from its checkout (see release/release.cjs)
# --   Integrity   Ok, or what is off: Misplaced (the base belongs at <drive>\Environments\Considera\Dev\Leprechaun\
# --               Leprechaun.Cli, a fork wherever its Config\Lazy.config RootRepoPath says; leprechaun integrity
# --               --fix moves them),
# --               Dirty (N), Behind N, Ahead N, Diverged, No upstream, Not a git repo
# --   Orgs, Suites, Projects   rows in its Data
# --   --detailed also counts its internal and external modules (folders under Modules\Internal and
# --   Modules\External) and commands (distinct .bat and .ps1 names under them, _ prefixed ones excluded)
# -- Ops (the first argument; view when none is given). <N|P|I> is an instance number, path or identifier
# -- (Vanguard.Leprechaun.Cli, or just Vanguard):
# --   view             lists every instance
# --   active           only the active instance, without searching the drives
# --   pick [<N|P|I>]   reinstalls from that instance, making it the active one: its Leprechaun-Install rebuilds the
# --                    bin forwarders to route every leprechaun command to it. Asks which when none is given. Runs
# --                    in a new window once this command has exited, since it rewrites the forwarders this command
# --                    is running through.
# --   upgrade [<N|P|I>]
# --                    brings a fork up to date with the base (there is only one: considera-core/Leprechaun.Cli
# --                    master). Without <N|P|I> it upgrades the active instance, but only when it is a fork and its
# --                    checked out branch is missing commits from the base; otherwise it says why and does nothing.
# --                    The fork gets an upstream remote at the base (added when missing), fetches it and merges
# --                    upstream/master into its checked out branch without committing (git merge --no-commit
# --                    --no-ff), so the upgrade is left as uncommitted changes to review and commit (or drop with
# --                    git merge --abort). Conflicts are left in place to resolve. Refuses a fork with uncommitted
# --                    changes. Upgrading the instance running this command happens in a new window once this
# --                    command has exited, since the merge rewrites the batch files it is running through.
# -- Flags:
# --   --detailed       adds the module and command counts (view, active, and the list pick and upgrade show)
# --   --root <Path>    also search this folder (repeatable; not with active)
# --   --offline        do not fetch, so Behind (and what upgrade finds missing) is as of the last fetch

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Instances"

function Show-Usage
{
    Write-Host "Usage: leprechaun instances [<Op>] [--detailed] [--root <Path>] [--offline]"
    Write-Host "  Ops (view when none is given):"
    Write-Host "    view                          list every instance"
    Write-Host "    active                        only the active instance (no search)"
    Write-Host "    pick [<N|P|I>]                reinstall from an instance so every leprechaun command routes to it"
    Write-Host "    upgrade [<N|P|I>]             merge the base's master into a fork's checked out branch, uncommitted"
    Write-Host "                                  (the active instance when it is a fork that is out of sync)"
    Write-Host "    N|P|I                         an instance number, path or identifier (Vanguard.Leprechaun.Cli, or just Vanguard)"
    Write-Host "  Flags:"
    Write-Host "    --detailed        also count internal and external modules and commands"
    Write-Host "    --root <Path>     also search this folder (repeatable)"
    Write-Host "    --offline         do not fetch before checking for incoming changes"
    Write-Host "  e.g. leprechaun instances upgrade, or leprechaun instances upgrade Vanguard"
}

# ARGUMENTS
# The first positional is the op and the second its target; flags may go anywhere.
$op = $null
$target = $null
$detailed = $false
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
        '^--into$' {
            Write-LeprechaunFail "--into is gone: upgrade applies to the fork's checked out branch, so switch to the branch first"
            exit 1
        }
        '^--root$' {
            if (-not $next -or $next.StartsWith("--")) { Write-LeprechaunFail "--root needs a path"; exit 1 }
            if (-not (Test-Path -LiteralPath $next -PathType Container)) { Write-LeprechaunFail "--root $next does not exist"; exit 1 }
            $extraRoots += ConvertTo-LeprechaunLongPath $next
            $i++
            continue
        }
        # These were flags before they became ops.
        '^--(view|active|pick|upgrade)$' {
            Write-LeprechaunFail "$argument is an op now: leprechaun instances $($argument.Substring(2)) ..."
            exit 1
        }
        '^-' {
            Write-LeprechaunFail "Unknown flag '$argument'. Run leprechaun instances --help"
            exit 1
        }
        default {
            if (-not $op)
            {
                $op = $argument.ToLowerInvariant()
                if ($op -eq "upgrade-from-base")
                {
                    Write-LeprechaunFail "upgrade-from-base is now upgrade: leprechaun instances upgrade [<N|P|I>]"
                    exit 1
                }
                if ($op -notin @("view", "active", "pick", "upgrade"))
                {
                    Write-LeprechaunFail "Unknown op '$argument'. Expected view, active, pick or upgrade"
                    exit 1
                }
                continue
            }
            if (-not $target -and $op -in @("pick", "upgrade")) { $target = $argument; continue }
            Write-LeprechaunFail "Unexpected argument '$argument'. Run leprechaun instances --help"
            exit 1
        }
    }
}
if (-not $op) { $op = "view" }
$activeOnly = $op -eq "active"
$pick = $op -eq "pick"
$upgrade = $op -eq "upgrade"
$pickValue = $null
$upgradeValue = $null
if ($pick) { $pickValue = $target }
if ($upgrade) { $upgradeValue = $target }

if ($activeOnly -and $extraRoots)
{
    Write-LeprechaunFail "active does not search, so it does not take --root"
    exit 1
}

# SEEK

$active = Get-LeprechaunActiveInstance
if ($active) { $active = ConvertTo-LeprechaunLongPath $active }
if ($activeOnly)
{
    # Nothing to seek: the active instance is named by the bin forwarders.
    if (-not $active -or -not (Test-LeprechaunInstance $active))
    {
        Write-LeprechaunWarn "No instance is built yet. Run leprechaun instances pick to install one"
        exit 1
    }
    $instancePaths = @($active)
}
else
{
    $instancePaths = Get-LeprechaunInstancePaths $extraRoots
}

# SELECT

# The listed instance with number $Value, or at path $Value, or $null.
function Find-Instance([string] $Value)
{
    if ($Value -match '^\d+$') { return $instances | Where-Object { $_.Id -eq [int] $Value } | Select-Object -First 1 }
    # An identifier (Vanguard.Leprechaun.Cli) or just its nickname (Vanguard), case insensitive.
    $byIdentifier = @($instances | Where-Object { $_.Identifier -eq $Value -or $_.Identifier -eq "$Value.Leprechaun.Cli" })
    if ($byIdentifier.Count -gt 1)
    {
        Write-LeprechaunFail "$($byIdentifier.Count) instances are $($byIdentifier[0].Identifier). Pick one by number or path"
        exit 1
    }
    if ($byIdentifier.Count -eq 1) { return $byIdentifier[0] }
    $wanted = ConvertTo-LeprechaunLongPath $Value
    $instances | Where-Object { $_.Path -eq $wanted } | Select-Object -First 1
}

function Confirm-Instances([string] $Question)
{
    (Read-Host "LeprechaunCLI:Leprechaun-Instances[?]: $Question [y/N]") -match '^(y|yes)$'
}

# UPGRADE

# Runs git in $Path with its output on screen and returns the exit code.
function Invoke-GitLive([string] $Path, [string[]] $GitArguments)
{
    $ErrorActionPreference = "Continue"
    & git -C $Path @GitArguments | Out-Host
    $LASTEXITCODE
}

# The fork to upgrade: $upgradeValue when given, else the active instance (or this one when none is built yet).
function Select-UpgradeTarget
{
    if ($upgradeValue)
    {
        $match = Find-Instance $upgradeValue
        if (-not $match)
        {
            Write-LeprechaunFail "No instance '$upgradeValue'. Pick a fork by number, path or identifier (e.g. Vanguard.Leprechaun.Cli or Vanguard)"
            exit 1
        }
        return $match
    }
    $default = $active
    if (-not $default) { $default = $LeprechaunCliRoot.TrimEnd("\") }
    $match = $instances | Where-Object { $_.Path -eq $default.TrimEnd("\") } | Select-Object -First 1
    if (-not $match)
    {
        Write-LeprechaunFail "The active instance $default was not found. Name a fork: leprechaun instances upgrade <N|P|I>"
        exit 1
    }
    $match
}

# Merges the one base's master into the fork's checked out branch without committing, so the upgrade lands as
# uncommitted (staged) changes on that branch; committing them records the merge. Only does anything when the
# fork is out of sync, i.e. its branch is missing commits from the base.
function Invoke-Upgrade
{
    $fork = Select-UpgradeTarget
    $path = $fork.Path
    $name = $fork.Identifier
    if ($fork.Type -ne "FORK")
    {
        Write-LeprechaunInfo "$name is the base itself, so there is nothing to upgrade it from. Name a fork: leprechaun instances upgrade <N|P|I>"
        exit 0
    }
    if (-not (Test-LeprechaunGitRepo $path))
    {
        Write-LeprechaunFail "$name is not a git repo, so it cannot be upgraded"
        exit 1
    }

    $branch = (Invoke-LeprechaunGit $path @("rev-parse", "--abbrev-ref", "HEAD")).Text
    if ((Invoke-LeprechaunGit $path @("rev-parse", "--verify", "-q", "MERGE_HEAD")).ExitCode -eq 0)
    {
        Write-LeprechaunFail "$name already has a merge in progress on $branch. Commit it or run git merge --abort in $path first"
        exit 1
    }

    # The base is always considera-core/Leprechaun.Cli, reached through an upstream remote (added when missing).
    $upstream = Invoke-LeprechaunGit $path @("remote", "get-url", "upstream")
    if ($upstream.ExitCode -ne 0)
    {
        Write-LeprechaunInfo "Adding the upstream remote $LeprechaunBaseUrl to $name"
        if ((Invoke-LeprechaunGit $path @("remote", "add", "upstream", $LeprechaunBaseUrl)).ExitCode -ne 0)
        {
            Write-LeprechaunFail "Could not add the upstream remote"
            exit 1
        }
    }
    elseif (-not (Test-LeprechaunBaseRemote $upstream.Text))
    {
        Write-LeprechaunFail "$name's upstream remote is $($upstream.Text), not the base. Run git remote set-url upstream $LeprechaunBaseUrl in $path"
        exit 1
    }
    if ($offline) { Write-LeprechaunInfo "Comparing $name's $branch with base $LeprechaunBaseBranch as of the last fetch" }
    else
    {
        Write-LeprechaunInfo "Fetching the base into $name"
        if ((Invoke-LeprechaunGit $path @("fetch", "--quiet", "upstream")).ExitCode -ne 0)
        {
            Write-LeprechaunFail "Could not fetch upstream"
            exit 1
        }
    }

    $baseRef = "upstream/$LeprechaunBaseBranch"
    $counted = Invoke-LeprechaunGit $path @("rev-list", "--count", "HEAD..$baseRef")
    if ($counted.ExitCode -ne 0)
    {
        Write-LeprechaunFail "Could not compare $branch with $baseRef. Run without --offline to fetch it"
        exit 1
    }
    $incoming = [int] $counted.Text
    if ($incoming -eq 0)
    {
        Write-LeprechaunInfo "$name's $branch is in sync: it already has everything in base $LeprechaunBaseBranch"
        exit 0
    }

    # Uncommitted changes of your own would get mixed into the upgrade's.
    $dirty = @((Invoke-LeprechaunGit $path @("status", "--porcelain")).Lines | Where-Object { $_ }).Count
    if ($dirty -gt 0)
    {
        Write-LeprechaunFail "$name has $dirty uncommitted change(s) on $branch. Commit or stash them first, so the upgrade's changes stay apart"
        exit 1
    }

    Write-LeprechaunInfo "$name's $branch is $incoming commit(s) behind base $LeprechaunBaseBranch; applying them to $branch uncommitted"
    $done = "Applied base $LeprechaunBaseBranch to $name's $branch as uncommitted changes. Review them with git status, then git commit to keep them (or git merge --abort to drop them)"
    $conflicted = "The upgrade conflicted in $name's $branch. Resolve the conflicts (git status lists them), then git commit (or git merge --abort to drop it)"

    # Merging into the instance running this command rewrites the batch files cmd is still reading, so it waits
    # for this command to exit and runs in a new window.
    if ($path -eq $LeprechaunCliRoot.TrimEnd("\"))
    {
        $pathText = $path -replace "'", "''"
        Start-LeprechaunDetached "Leprechaun: upgrading $name from base" @"
Write-Host 'LeprechaunCLI:Leprechaun-Instances[I]: Merging $baseRef into $branch in $pathText without committing'
& git -C '$pathText' merge --no-commit --no-ff $baseRef
if (`$LASTEXITCODE -eq 0) { Write-Host 'LeprechaunCLI:Leprechaun-Instances[I]: $($done -replace "'", "''")' }
else { Write-Host 'LeprechaunCLI:Leprechaun-Instances[W]: $($conflicted -replace "'", "''")' -ForegroundColor Yellow }
"@
        Write-LeprechaunInfo "$name is running this command, so the upgrade is applied in a new window once it exits"
        exit 0
    }

    if ((Invoke-GitLive $path @("merge", "--no-commit", "--no-ff", $baseRef)) -eq 0) { Write-LeprechaunInfo $done; exit 0 }
    Write-LeprechaunWarn $conflicted
    exit 1
}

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

if (-not $offline) { Write-LeprechaunInfo "Fetching $($instancePaths.Count) instance(s) to check for incoming changes" }

$number = 0
$instanceFacts = @{}
$instances = foreach ($path in $instancePaths)
{
    $number++
    $info = Get-LeprechaunInstanceInfo $path
    $state = Get-LeprechaunRepoState "" $info.ExpectedPath $path (-not $offline)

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

    $origin = $info.Origin
    $type = $info.Type

    $data = Join-Path $path "Data"
    $orgFolders = Join-Path $data "Organizations"
    $suiteFiles = @(Get-ChildItem -Path (Join-Path $orgFolders "*\Suites.csv") -File -ErrorAction SilentlyContinue | ForEach-Object FullName)
    $projectFiles = @(Get-ChildItem -Path (Join-Path $orgFolders "*\*\Projects.csv") -File -ErrorAction SilentlyContinue | ForEach-Object FullName)

    $isActive = $active -and $active.TrimEnd("\") -eq $path
    $instance = [ordered]@{
        Id        = $number
        Identifier = $info.Identifier
        Type       = $type
        Active     = $(if ($isActive) { "YES" } else { "NO" })
        Version   = $version
        Orgs      = @(Read-LeprechaunCsv (Join-Path $data "Organizations.csv")).Count
        Suites    = Measure-Rows $suiteFiles
        Projects  = Measure-Rows $projectFiles
    }
    if ($detailed)
    {
        $instance["Integrity"] = $integrity
        $instance["Origin"] = $origin
        $instance["Branch"] = $state.Branch
        $internal = Measure-Modules (Join-Path $path "Modules\Internal")
        $external = Measure-Modules (Join-Path $path "Modules\External")
        $instance["InternalModules"] = $internal.Modules
        $instance["InternalCommands"] = $internal.Commands
        $instance["ExternalModules"] = $external.Modules
        $instance["ExternalCommands"] = $external.Commands
    }
    $instance["Path"] = $path
    # What pick and upgrade need, whether or not --detailed shows it.
    $instanceFacts[$number] = [pscustomobject]@{ Origin = $origin; Integrity = $integrity; Branch = $state.Branch }
    [pscustomobject]$instance
}
$instances = @($instances)

if ($instances.Count -eq 0)
{
    Write-LeprechaunWarn "No Leprechaun instances found. Use --root <Path> to search somewhere else"
    exit 1
}

Write-Host ""
$shown = $instances
$shown | Format-List | Out-String -Width 4096 | ForEach-Object { $_.Trim("`r", "`n") } | Write-Host
Write-Host ""
if ($active) { Write-LeprechaunInfo "Every leprechaun command routes to the Active instance: $active" }
else { Write-LeprechaunWarn "No instance is built yet. Run leprechaun instances pick to install one" }

if ($upgrade) { Invoke-Upgrade }
if (-not $pick) { exit 0 }

# PICK
if (-not $pickValue)
{
    $pickValue = Read-Host "LeprechaunCLI:Leprechaun-Instances[?]: Reinstall from which instance? [number, path or identifier, Enter to cancel]"
    if (-not $pickValue) { Write-LeprechaunInfo "Nothing picked"; exit 0 }
}
$picked = Find-Instance $pickValue
if (-not $picked)
{
    Write-LeprechaunFail "No instance '$pickValue'. Pick an instance by number, path or identifier (e.g. Base.Leprechaun.Cli or Base)"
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
$pickedIntegrity = $instanceFacts[$picked.Id].Integrity
if ($pickedIntegrity -ne "Ok") { Write-LeprechaunWarn "Instance $($picked.Id) integrity: $pickedIntegrity" }

$installerText = $installer -replace "'", "''"
$pathText = $picked.Path -replace "'", "''"
Start-LeprechaunDetached "Leprechaun: reinstalling from $($picked.Path)" @"
Write-Host 'LeprechaunCLI:Leprechaun-Instances[I]: Reinstalling from $pathText'
& '$installerText'
Write-Host 'LeprechaunCLI:Leprechaun-Instances[I]: Every leprechaun command now routes to $pathText. Open a new terminal if leprechaun is not found'
"@
Write-LeprechaunInfo "Reinstalling from instance $($picked.Id) ($($picked.Path)) in a new window once this command exits"
exit 0
