[OutputType([void])]
param
(
    # leprechaun instances [view | active | pick [<N|P|I>] | upgrade-from-base [<N|P|I>]] [--detailed] [--into <Branch>] [--root <Path>] [--offline] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Instances
# leprechaun instances [<Op>] [--detailed] [--into <Branch>] [--root <Path>] [--offline]
# -- Seeks every Leprechaun instance on this machine (Leprechaun.Cli clones and forks, whatever their folder is
# -- called) and lists them. This is the only command that searches for instances; every other command runs
# -- from the active instance, the one the bin forwarders route to.
# -- An instance is a folder holding Dispatch\Leprechaun.bat and Modules\External\Bootstrap\
# -- FnExternalBootstrapShortcuts.bat. Every fixed drive is searched up to 5 levels deep, skipping system folders,
# -- AppData, node_modules and the like, and never descending into a git repo or an instance.
# -- Each instance prints as its own block, one field per line:
# --   Identifier  Base.Leprechaun.Cli, or <Nickname>.Leprechaun.Cli for a fork: its repo name without Leprechaun.Cli,
# --               LazyPolyRepoExpress or lpre (Vanguard-LazyPolyRepoExpress -> Vanguard.Leprechaun.Cli)
# --   Type        BASE for a clone of considera-core/Leprechaun.Cli (or its old name LazyPolyRepoExpress), else FORK
# --   Active      YES for the instance the bin forwarders route to, else NO
# --   Version     newest release tag reachable from its checkout (see release/release.cjs)
# --   Integrity   Ok, or what is off: Misplaced (not at <drive>\Environments\Considera\Dev\Leprechaun\Leprechaun.Cli),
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
# --   upgrade-from-base [<N|P|I>]
# --                    brings a fork up to date with the base's master, as the README describes: a public fork (a
# --                    GitHub fork of the base) is synced on GitHub with gh repo sync, then its local default branch
# --                    fast forwards; a private fork (an import), or a public one that has diverged, gets an
# --                    upstream remote (added when missing), fetches it and merges upstream/master into its default
# --                    branch, then asks before pushing it to origin. When that branch is not checked out, the merge
# --                    runs in a temporary worktree, so the current checkout and its uncommitted changes are
# --                    untouched. A conflicted merge is aborted. Asks which fork when there are several and none is
# --                    given.
# -- Flags:
# --   --detailed       adds the module and command counts (view, active, and the list pick and upgrade-from-base show)
# --   --into <Branch>  upgrade-from-base only: upgrade this branch of the fork instead of its default branch (always
# --                    merged locally; it does not need to exist on origin yet)
# --   --root <Path>    also search this folder (repeatable; not with active)
# --   --offline        do not fetch, so Behind is as of the last fetch

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Instances"

function Show-Usage
{
    Write-Host "Usage: leprechaun instances [<Op>] [--detailed] [--into <Branch>] [--root <Path>] [--offline]"
    Write-Host "  Ops (view when none is given):"
    Write-Host "    view                          list every instance"
    Write-Host "    active                        only the active instance (no search)"
    Write-Host "    pick [<N|P|I>]                reinstall from an instance so every leprechaun command routes to it"
    Write-Host "    upgrade-from-base [<N|P|I>]   merge the base's master into a fork; forks only"
    Write-Host "    N|P|I                         an instance number, path or identifier (Vanguard.Leprechaun.Cli, or just Vanguard)"
    Write-Host "  Flags:"
    Write-Host "    --detailed        also count internal and external modules and commands"
    Write-Host "    --into <Branch>   upgrade-from-base: merge into this branch instead of the default"
    Write-Host "    --root <Path>     also search this folder (repeatable)"
    Write-Host "    --offline         do not fetch before checking for incoming changes"
    Write-Host "  e.g. leprechaun instances upgrade-from-base Vanguard --into v2-sync"
}

# ARGUMENTS
# The first positional is the op and the second its target; flags may go anywhere.
$op = $null
$target = $null
$detailed = $false
$into = $null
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
            if (-not $next -or $next.StartsWith("--")) { Write-LeprechaunFail "--into needs a branch"; exit 1 }
            $into = $next
            $i++
            continue
        }
        '^--root$' {
            if (-not $next -or $next.StartsWith("--")) { Write-LeprechaunFail "--root needs a path"; exit 1 }
            if (-not (Test-Path -LiteralPath $next -PathType Container)) { Write-LeprechaunFail "--root $next does not exist"; exit 1 }
            $extraRoots += ConvertTo-LeprechaunLongPath $next
            $i++
            continue
        }
        # These were flags before they became ops.
        '^--(view|active|pick|upgrade-from-base)$' {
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
                if ($op -notin @("view", "active", "pick", "upgrade-from-base"))
                {
                    Write-LeprechaunFail "Unknown op '$argument'. Expected view, active, pick or upgrade-from-base"
                    exit 1
                }
                continue
            }
            if (-not $target -and $op -in @("pick", "upgrade-from-base")) { $target = $argument; continue }
            Write-LeprechaunFail "Unexpected argument '$argument'. Run leprechaun instances --help"
            exit 1
        }
    }
}
if (-not $op) { $op = "view" }
$activeOnly = $op -eq "active"
$pick = $op -eq "pick"
$upgrade = $op -eq "upgrade-from-base"
$pickValue = $null
$upgradeValue = $null
if ($pick) { $pickValue = $target }
if ($upgrade) { $upgradeValue = $target }

if ($into -and -not $upgrade)
{
    Write-LeprechaunFail "--into only goes with upgrade-from-base"
    exit 1
}
if ($activeOnly -and $extraRoots)
{
    Write-LeprechaunFail "active does not search, so it does not take --root"
    exit 1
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
if ($active) { $active = ConvertTo-LeprechaunLongPath $active }
if ($activeOnly)
{
    # Nothing to seek: the active instance is named by the bin forwarders.
    if (-not $active -or -not (Test-Instance $active))
    {
        Write-LeprechaunWarn "No instance is built yet. Run leprechaun instances pick to install one"
        exit 1
    }
    $candidates = @($active)
}
else
{
    $drives = @([IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq "Fixed" -and $_.IsReady } | ForEach-Object { $_.RootDirectory.FullName })
    Write-LeprechaunInfo "Seeking Leprechaun instances on $($drives -join ', ')$(if ($extraRoots) { ' and ' + ($extraRoots -join ', ') })"
    # Known instances are always included, even outside the searched depth.
    $candidates = @($LeprechaunCliRoot) + @(Find-Instances ($drives + $extraRoots) 5)
    if ($active) { $candidates += $active }
}
$seen = @{}
$instancePaths = @()
foreach ($candidate in $candidates)
{
    if (-not $candidate -or -not (Test-Instance $candidate)) { continue }
    $full = ConvertTo-LeprechaunLongPath $candidate
    if ($seen.ContainsKey($full.ToLowerInvariant())) { continue }
    $seen[$full.ToLowerInvariant()] = $true
    $instancePaths += $full
}
$instancePaths = @($instancePaths | Sort-Object)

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

function Get-CommitCount([string] $Path, [string] $Range)
{
    $counted = Invoke-LeprechaunGit $Path @("rev-list", "--count", $Range)
    if ($counted.ExitCode -ne 0) { return -1 }
    [int] $counted.Text
}

function Select-Fork
{
    $forks = @($instances | Where-Object { $_.Type -eq "FORK" })
    if ($forks.Count -eq 0)
    {
        Write-LeprechaunFail "No forks found to upgrade"
        exit 1
    }
    $value = $upgradeValue
    if (-not $value)
    {
        if ($forks.Count -eq 1) { return $forks[0] }
        $value = Read-Host "LeprechaunCLI:Leprechaun-Instances[?]: Upgrade which fork from base? [$(($forks | ForEach-Object { "$($_.Id) ($($_.Identifier))" }) -join ', '), Enter to cancel]"
        if (-not $value) { Write-LeprechaunInfo "Nothing picked"; exit 0 }
    }
    $match = Find-Instance $value
    if (-not $match)
    {
        Write-LeprechaunFail "No instance '$value'. Pick a fork by number, path or identifier (e.g. Vanguard.Leprechaun.Cli or Vanguard)"
        exit 1
    }
    if ($match.Type -ne "FORK")
    {
        Write-LeprechaunFail "$($match.Identifier) is the base itself; upgrade-from-base is for forks"
        exit 1
    }
    $match
}

# Public when GitHub says the fork's origin is a fork whose parent is the base; private otherwise (an import, as
# the README's private usage steps make), and also when gh is missing, since the private steps work for both.
function Get-ForkKind($Fork)
{
    $origin = $instanceFacts[$Fork.Id].Origin
    if (-not (Get-Command gh -ErrorAction SilentlyContinue))
    {
        Write-LeprechaunWarn "gh is not installed, so $($Fork.Identifier) is upgraded with the private fork steps"
        return "private"
    }
    if ($origin -notmatch '^[^/\s]+/[^/\s]+$') { return "private" }
    $ErrorActionPreference = "Continue"
    $json = (& gh repo view $origin --json isFork,parent 2>$null) -join "`n"
    $viewed = $LASTEXITCODE -eq 0
    $ErrorActionPreference = "Stop"
    if (-not $viewed -or -not $json)
    {
        Write-LeprechaunWarn "gh could not read $origin, so it is upgraded with the private fork steps"
        return "private"
    }
    $repo = $json | ConvertFrom-Json
    if ($repo.isFork -and $repo.parent -and (Test-LeprechaunBaseRemote "https://github.com/$($repo.parent.owner.login)/$($repo.parent.name)")) { return "public" }
    "private"
}

# Fast forwards the local $Branch to origin's, so a merge and push build on what origin already has. Fails
# (returns $false) when they have diverged.
function Sync-LocalBranch([string] $Path, [string] $Branch, [string] $Current, [string] $Name)
{
    if ((Invoke-LeprechaunGit $Path @("rev-parse", "--verify", "-q", "refs/heads/$Branch")).ExitCode -ne 0)
    {
        return (Invoke-LeprechaunGit $Path @("branch", $Branch, "origin/$Branch")).ExitCode -eq 0
    }
    $behind = Get-CommitCount $Path "$Branch..origin/$Branch"
    $ahead = Get-CommitCount $Path "origin/$Branch..$Branch"
    if ($behind -le 0) { return $true }
    if ($ahead -gt 0)
    {
        Write-LeprechaunFail "$Name's local $Branch and origin/$Branch have diverged (+$ahead -$behind). Reconcile them first"
        return $false
    }
    Write-LeprechaunInfo "Fast forwarding $Name's local $Branch by $behind commit(s) from origin"
    if ($Current -eq $Branch) { return (Invoke-GitLive $Path @("merge", "--ff-only", "--autostash", "origin/$Branch")) -eq 0 }
    (Invoke-GitLive $Path @("fetch", ".", "origin/${Branch}:$Branch")) -eq 0
}

# Merges upstream/<base branch> into $Branch: in place when it is checked out, else in a temporary worktree.
# Aborts on conflicts. Returns $true when merged.
function Merge-FromBase([string] $Path, [string] $Branch, [string] $Current, [string] $Name)
{
    $baseRef = "upstream/$LeprechaunBaseBranch"
    $message = "Merge Leprechaun.Cli $LeprechaunBaseBranch into $Branch (leprechaun instances upgrade-from-base)"
    $mergePath = $Path
    $worktree = $null
    if ($Current -ne $Branch)
    {
        $worktree = Join-Path $env:TEMP ("leprechaun-upgrade-" + [guid]::NewGuid().ToString("N").Substring(0, 8))
        Write-LeprechaunInfo "$Name is on $Current, so $Branch is merged in a temporary worktree at $worktree"
        if ((Invoke-GitLive $Path @("worktree", "add", "--quiet", $worktree, $Branch)) -ne 0)
        {
            Write-LeprechaunFail "Could not check $Branch out into a worktree. Is it checked out in another one?"
            return $false
        }
        $mergePath = $worktree
    }

    try
    {
        Write-LeprechaunInfo "Merging $baseRef into $Branch"
        $mergeArguments = @("merge", "--no-edit", "-m", $message)
        if (-not $worktree) { $mergeArguments += "--autostash" }
        if ((Invoke-GitLive $mergePath ($mergeArguments + $baseRef)) -eq 0) { return $true }

        Write-LeprechaunFail "The merge conflicted, so it was aborted and $Branch is unchanged. Merge $baseRef into $Branch yourself to resolve it"
        Invoke-LeprechaunGit $mergePath @("merge", "--abort") | Out-Null
        return $false
    }
    finally
    {
        if ($worktree) { Invoke-LeprechaunGit $Path @("worktree", "remove", "--force", $worktree) | Out-Null }
    }
}

function Invoke-UpgradeFromBase
{
    $fork = Select-Fork
    $path = $fork.Path
    $name = $fork.Identifier
    $origin = $instanceFacts[$fork.Id].Origin
    if (-not (Test-LeprechaunGitRepo $path))
    {
        Write-LeprechaunFail "$name is not a git repo, so it cannot be upgraded"
        exit 1
    }

    $branch = "master"
    $head = Invoke-LeprechaunGit $path @("symbolic-ref", "--short", "refs/remotes/origin/HEAD")
    if ($head.ExitCode -eq 0 -and $head.Text -match '^origin/(.+)$') { $branch = $Matches[1] }
    $isDefault = $true
    if ($into -and $into -ne $branch)
    {
        $branch = $into
        $isDefault = $false
        $exists = (Invoke-LeprechaunGit $path @("rev-parse", "--verify", "-q", "refs/heads/$branch")).ExitCode -eq 0 -or
            (Invoke-LeprechaunGit $path @("rev-parse", "--verify", "-q", "refs/remotes/origin/$branch")).ExitCode -eq 0
        if (-not $exists)
        {
            Write-LeprechaunFail "$name has no branch $branch, locally or on origin"
            exit 1
        }
    }
    $current = (Invoke-LeprechaunGit $path @("rev-parse", "--abbrev-ref", "HEAD")).Text
    $kind = Get-ForkKind $fork
    $branchLabel = "branch $branch"
    if ($isDefault) { $branchLabel = "default branch $branch" }
    Write-LeprechaunInfo "$name is a $kind fork ($origin); upgrading its $branchLabel"

    # The README's private steps: an upstream remote at the base, fetched. Public forks fetch it too, to count.
    $upstream = Invoke-LeprechaunGit $path @("remote", "get-url", "upstream")
    if ($upstream.ExitCode -ne 0)
    {
        Write-LeprechaunInfo "Adding the upstream remote $LeprechaunBaseUrl"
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
    Write-LeprechaunInfo "Fetching upstream and origin"
    if ((Invoke-LeprechaunGit $path @("fetch", "--quiet", "upstream")).ExitCode -ne 0)
    {
        Write-LeprechaunFail "Could not fetch upstream"
        exit 1
    }
    Invoke-LeprechaunGit $path @("fetch", "--quiet", "origin") | Out-Null

    # Incoming is what neither the local branch nor origin's has yet; either may be missing.
    $have = @("refs/heads/$branch", "refs/remotes/origin/$branch") |
        Where-Object { (Invoke-LeprechaunGit $path @("rev-parse", "--verify", "-q", $_)).ExitCode -eq 0 }
    $counted = Invoke-LeprechaunGit $path (@("rev-list", "--count", "upstream/$LeprechaunBaseBranch", "--not") + $have)
    if ($counted.ExitCode -ne 0)
    {
        Write-LeprechaunFail "Could not compare $branch with upstream/$LeprechaunBaseBranch"
        exit 1
    }
    $incoming = [int] $counted.Text
    if ($incoming -eq 0)
    {
        Write-LeprechaunInfo "$name's $branch already has everything in base $LeprechaunBaseBranch"
        exit 0
    }

    # Merging in place rewrites the batch files cmd is still reading for this command.
    if ($current -eq $branch -and $path -eq $LeprechaunCliRoot.TrimEnd("\"))
    {
        Write-LeprechaunFail "$name has $branch checked out and is running this command. Switch it to another branch, or run this from another instance"
        exit 1
    }

    if (-not (Confirm-Instances "Upgrade $name ($kind fork) with $incoming commit(s) from base $LeprechaunBaseBranch into $branch?"))
    {
        Write-LeprechaunInfo "Left $name as it is"
        exit 0
    }

    # gh repo sync syncs a branch from the parent's branch of the same name, so only the default branch.
    if ($kind -eq "public" -and $isDefault)
    {
        Write-LeprechaunInfo "Syncing $origin $branch on GitHub from its parent"
        $ErrorActionPreference = "Continue"
        & gh repo sync $origin --branch $branch | Out-Host
        $synced = $LASTEXITCODE -eq 0
        $ErrorActionPreference = "Stop"
        if ($synced)
        {
            Invoke-LeprechaunGit $path @("fetch", "--quiet", "origin") | Out-Null
            if (-not (Sync-LocalBranch $path $branch $current $name)) { exit 1 }
            Write-LeprechaunInfo "$name's $branch is up to date with base $LeprechaunBaseBranch"
            if ($current -ne $branch) { Write-LeprechaunInfo "$name stays on $current; run git merge $branch there when you are ready" }
            exit 0
        }
        Write-LeprechaunWarn "gh repo sync failed (the fork's $branch has likely diverged from base); merging locally instead"
    }

    if (-not (Sync-LocalBranch $path $branch $current $name)) { exit 1 }
    if (-not (Merge-FromBase $path $branch $current $name)) { exit 1 }
    Write-LeprechaunInfo "Merged $incoming commit(s) from base $LeprechaunBaseBranch into $name's $branch"

    if (Confirm-Instances "Push $branch to origin ($origin)?")
    {
        if ((Invoke-GitLive $path @("push", "origin", $branch)) -ne 0)
        {
            Write-LeprechaunFail "Could not push $branch. Push it yourself from $path"
            exit 1
        }
    }
    else
    {
        Write-LeprechaunInfo "Not pushed. Run git push origin $branch in $path when you are ready"
    }
    if ($current -ne $branch) { Write-LeprechaunInfo "$name stays on $current; run git merge $branch there when you are ready" }
    exit 0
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

# Base.Leprechaun.Cli for the base, <Nickname>.Leprechaun.Cli for a fork: the repo name (or folder name without an
# origin) minus Leprechaun.Cli, LazyPolyRepoExpress and lpre, e.g. Vanguard-LazyPolyRepoExpress -> Vanguard.
function Get-InstanceIdentifier([string] $Type, [string] $RepoName)
{
    if ($Type -eq "BASE") { return "Base.Leprechaun.Cli" }
    $nickname = ($RepoName -replace '(?i)leprechaun\.cli|lazypolyrepoexpress|lpre', '').Trim("-", ".", "_", " ")
    if (-not $nickname) { $nickname = "Fork" }
    "$nickname.Leprechaun.Cli"
}

$expectedCli = (Get-LeprechaunRepos | Where-Object { $_.Id -eq "cli" }).ExpectedPath
if (-not $offline) { Write-LeprechaunInfo "Fetching $($instancePaths.Count) instance(s) to check for incoming changes" }

$number = 0
$instanceFacts = @{}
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
    if ($state.Remote -match '[/:](?<repo>[^/:]+/[^/]+?)(\.git)?/?$') { $origin = $Matches.repo }
    elseif ($state.Remote) { $origin = $state.Remote }

    # BASE is a clone of considera-core/Leprechaun.Cli itself; anything else is a FORK of it.
    $type = "FORK"
    if (Test-LeprechaunBaseRemote $state.Remote) { $type = "BASE" }
    $repoName = Split-Path -Leaf $path
    if ($origin -match '/(?<name>[^/]+)$') { $repoName = $Matches.name }

    $data = Join-Path $path "Data"
    $orgFolders = Join-Path $data "Organizations"
    $suiteFiles = @(Get-ChildItem -Path (Join-Path $orgFolders "*\Suites.csv") -File -ErrorAction SilentlyContinue | ForEach-Object FullName)
    $projectFiles = @(Get-ChildItem -Path (Join-Path $orgFolders "*\*\Projects.csv") -File -ErrorAction SilentlyContinue | ForEach-Object FullName)

    $isActive = $active -and $active.TrimEnd("\") -eq $path
    $instance = [ordered]@{
        Id        = $number
        Identifier = Get-InstanceIdentifier $type $repoName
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
    # What pick and upgrade-from-base need, whether or not --detailed shows it.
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

if ($upgrade) { Invoke-UpgradeFromBase }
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
