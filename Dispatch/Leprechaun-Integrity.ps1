[OutputType([void])]
param
(
    # leprechaun integrity [--fix] [--update] [--root <Path>] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Integrity
# leprechaun integrity [--fix] [--update] [--root <Path>]
# -- Checks each Leprechaun repo (Bff, Gui, Proxy) and every Leprechaun instance on this machine (the base
# -- Leprechaun.Cli and its forks, found the same way leprechaun instances finds them):
# --   Location  Ok when it is where it belongs: Bff, Gui and Proxy at <suite>\<Repo> and the base at
# --             <suite>\Leprechaun.Cli, where <suite> is always <drive>\Environments\Considera\Dev\Leprechaun
# --             (whichever instance runs this); a fork anywhere, as long as it is where the RootRepoPath of its own
# --             Config\Lazy.config says. Misplaced when it was found elsewhere, Missing when it was not found at all
# --             (Leprechaun.Cli is Missing when no base instance exists)
# -- Also warns when the lpre organization and suite data (what FnAppLaunch and leprechaun gui launch from) put
# -- the suite anywhere but <suite>.
# --   Tree      Clean, or Dirty with its count of uncommitted changes
# --   Sync      after a fetch: Up to date, Behind N (incoming changes), Ahead N, Diverged, No upstream
# -- Flags:
# --   --fix         moves misplaced repos and instances to their expected path (a fork to its RootRepoPath; to keep
# --                 a fork where it is, change its RootRepoPath instead) and clones missing ones there. The
# --                 running and active instances are moved last, after confirmation, by a new window once this one
# --                 has finished, which then rebuilds the bin forwarders when the active one moved.
# --   --update      fast forward pulls every repo and instance that is behind. A dirty one asks first, then pulls
# --                 with --autostash so its changes are kept.
# --   --root <Path> also search this folder for instances (repeatable)
# -- Exits 1 while anything is missing, misplaced or behind.

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Integrity"

$fix = $false
$update = $false
$extraRoots = @()
for ($i = 0; $i -lt $Arguments.Count; $i++)
{
    $argument = $Arguments[$i]
    if (-not $argument) { continue }
    $next = $null
    if ($i + 1 -lt $Arguments.Count) { $next = $Arguments[$i + 1] }
    switch -Regex ($argument)
    {
        '^(--help|-h|/\?)$' {
            Write-Host "Usage: leprechaun integrity [--fix] [--update] [--root <Path>]"
            Write-Host "  --fix           move misplaced repos and instances to the right place and clone missing ones"
            Write-Host "  --update        pull repos and instances with incoming changes (asks first when one is dirty)"
            Write-Host "  --root <Path>   also search this folder for instances (repeatable)"
            exit 0
        }
        '^--fix$' { $fix = $true; continue }
        '^--update$' { $update = $true; continue }
        '^--root$' {
            if (-not $next -or $next.StartsWith("--")) { Write-LeprechaunFail "--root needs a path"; exit 1 }
            if (-not (Test-Path -LiteralPath $next -PathType Container)) { Write-LeprechaunFail "--root $next does not exist"; exit 1 }
            $extraRoots += ConvertTo-LeprechaunLongPath $next
            $i++
            continue
        }
        default {
            Write-LeprechaunFail "Unknown argument '$argument'. Run leprechaun integrity --help"
            exit 1
        }
    }
}

function Confirm-Leprechaun([string] $Question)
{
    $answer = Read-Host "LeprechaunCLI:Leprechaun-Integrity[?]: $Question [y/N]"
    $answer -match '^(y|yes)$'
}

function Get-RowState($Row, [string] $Path, [bool] $Fetch)
{
    Get-LeprechaunRepoState $Row.Name $Row.ExpectedPath $Path $Fetch
}

function Show-States($States)
{
    $States | Select-Object Repo, Location, Branch, Tree, Sync, Path |
        Format-Table -AutoSize | Out-String -Width 4096 | ForEach-Object { $_.TrimEnd() } | Write-Host
    Write-Host ""
}

function Test-SamePath([string] $A, [string] $B)
{
    $A -and $B -and $A.TrimEnd("\") -eq $B.TrimEnd("\")
}

# ROWS
# One row per thing to check: the Bff, Gui and Proxy repos, then every instance. Each has Id, Name, ExpectedPath,
# Url (to clone it when missing), Port (apps only) and IsInstance.
$repos = Get-LeprechaunRepos
$appRepos = @($repos | Where-Object { $_.Id -ne "cli" })
$cliRepo = $repos | Where-Object { $_.Id -eq "cli" } | Select-Object -First 1
$paths = Find-LeprechaunRepoPaths $appRepos

$rows = @()
foreach ($repo in $appRepos)
{
    $rows += [pscustomobject]@{
        Id = $repo.Id; Name = $repo.Name; ExpectedPath = $repo.ExpectedPath; Url = $repo.Url; Port = $repo.Port; IsInstance = $false
    }
}

$runningRoot = ConvertTo-LeprechaunLongPath $LeprechaunCliRoot
$activeRoot = Get-LeprechaunActiveInstance
if ($activeRoot) { $activeRoot = ConvertTo-LeprechaunLongPath $activeRoot }
$instanceRows = @()
foreach ($path in (Get-LeprechaunInstancePaths $extraRoots))
{
    $info = Get-LeprechaunInstanceInfo $path
    $id = "instance:" + $path.ToLowerInvariant()
    $instanceRows += [pscustomobject]@{
        Id = $id; Name = $info.Identifier; ExpectedPath = $info.ExpectedPath; Url = $null; Port = $null; IsInstance = $true
        IsFork = $info.Type -eq "FORK"
    }
    $paths[$id] = $path
}
if (-not @($instanceRows | Where-Object { $_.Name -eq "Base.Leprechaun.Cli" }).Count)
{
    # No base instance anywhere, so the base Leprechaun.Cli is missing like any other repo.
    $instanceRows += [pscustomobject]@{
        Id = "cli"; Name = "Base.Leprechaun.Cli"; ExpectedPath = $cliRepo.ExpectedPath; Url = $LeprechaunBaseUrl; Port = $null; IsInstance = $true
    }
    $paths["cli"] = $null
}
$rows = @($rows | Sort-Object Name) + @($instanceRows | Sort-Object Name, Id)

Write-LeprechaunInfo "Fetching $($rows.Count) repo(s) and instance(s) to check for incoming changes"
$states = @{}
foreach ($row in $rows) { $states[$row.Id] = Get-RowState $row $paths[$row.Id] $true }
Show-States ($rows | ForEach-Object { $states[$_.Id] })

foreach ($row in $rows)
{
    $state = $states[$row.Id]
    if ($state.Location -ne "Ok")
    {
        if ($row.IsFork) { Write-LeprechaunWarn "$($row.Name) is at $($state.Path), but its Config\Lazy.config RootRepoPath is $($row.ExpectedPath). Move it there (--fix) or change RootRepoPath to where it is" }
        else { Write-LeprechaunWarn "$($row.Name) belongs at $($row.ExpectedPath)" }
    }
    if (-not $row.IsInstance -and $state.Remote -and $state.Remote -notmatch ([regex]::Escape($row.Name) + '(\.git)?$'))
    {
        Write-LeprechaunWarn "$($row.Name) has origin $($state.Remote), which does not look like $($row.Name)"
    }
}

# FnAppLaunch finds Bff, Gui and Proxy through the lpre data, so it must point at the suite folder too.
$suitePath = Get-LeprechaunSuitePath
$suiteDataPath = Get-LeprechaunSuiteDataPath
$dataMisplaced = $suiteDataPath -and $suiteDataPath.TrimEnd("\") -ne $suitePath.TrimEnd("\")
if ($dataMisplaced)
{
    Write-LeprechaunWarn "This instance's Data puts the Leprechaun suite at $suiteDataPath, not $suitePath, so leprechaun gui and FnAppLaunch look for Bff, Gui and Proxy in the wrong place. Set the lpre OrganizationRootPath in $(Join-Path $LeprechaunDataRoot 'Organizations.csv') to $LeprechaunOrgRoot (and the lpre SuiteRootPath to $LeprechaunSuiteRoot)"
}

# FIX
# The running instance cannot move itself, and moving the active one breaks the bin forwarders cmd is reading, so
# both move in a new window once this one exits.
$deferredMoves = @()
if ($fix)
{
    $targets = @{}
    foreach ($row in $rows)
    {
        $state = $states[$row.Id]
        $target = $row.ExpectedPath
        if ($state.Location -eq "Ok") { continue }

        if ((Test-Path -LiteralPath $target) -and @(Get-ChildItem -LiteralPath $target -Force).Count -gt 0)
        {
            Write-LeprechaunFail "Cannot fix $($row.Name): $target already exists and is not empty"
            continue
        }
        if ($targets.ContainsKey($target.ToLowerInvariant()))
        {
            Write-LeprechaunFail "Cannot fix $($row.Name): $($targets[$target.ToLowerInvariant()]) is already going to $target"
            continue
        }

        if ($state.Location -eq "Missing")
        {
            Write-LeprechaunInfo "Cloning $($row.Url) into $target"
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            $ErrorActionPreference = "Continue"
            & git clone $row.Url $target
            $cloned = $LASTEXITCODE -eq 0
            $ErrorActionPreference = "Stop"
            if (-not $cloned) { Write-LeprechaunFail "Could not clone $($row.Url)"; continue }
            $paths[$row.Id] = $target
            $targets[$target.ToLowerInvariant()] = $row.Name
            continue
        }

        # Misplaced
        $source = $paths[$row.Id]
        if ((Split-Path -Qualifier $source) -ne (Split-Path -Qualifier $target))
        {
            Write-LeprechaunFail "Cannot move $($row.Name) across drives ($source -> $target). Move it yourself"
            continue
        }
        $isRunning = Test-SamePath $source $runningRoot
        $isActive = Test-SamePath $source $activeRoot
        if ($isRunning -or $isActive)
        {
            $deferredMoves += [pscustomobject]@{ Name = $row.Name; From = $source; To = $target; IsActive = $isActive }
            $targets[$target.ToLowerInvariant()] = $row.Name
            continue
        }
        if ($row.Port -and (Test-LeprechaunListening $row.Port))
        {
            Write-LeprechaunFail "Cannot move $($row.Name): it is running on port $($row.Port). Stop it first"
            continue
        }

        Write-LeprechaunInfo "Moving $($row.Name) from $source to $target"
        try
        {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
            Move-Item -LiteralPath $source -Destination $target
            $paths[$row.Id] = $target
            $targets[$target.ToLowerInvariant()] = $row.Name
        }
        catch
        {
            Write-LeprechaunFail "Could not move $($row.Name) ($($_.Exception.Message)). Close anything using $source (editors, terminals, running apps) and retry"
        }
    }
}

# UPDATE
if ($update)
{
    foreach ($row in $rows)
    {
        $path = $paths[$row.Id]
        if (-not $path) { continue }
        # Refresh, since --fix may have moved or cloned it; the fetch above is still current.
        $state = Get-RowState $row $path $false
        $states[$row.Id] = $state
        if ($state.Behind -eq 0) { continue }
        if ($state.Ahead -gt 0)
        {
            Write-LeprechaunFail "$($row.Name) has diverged from its upstream (+$($state.Ahead) -$($state.Behind)). Rebase or merge it yourself"
            continue
        }

        $pull = @("pull", "--ff-only")
        if ($state.Changes -gt 0)
        {
            if (-not (Confirm-Leprechaun "$($row.Name) has $($state.Changes) uncommitted change(s). Pull $($state.Behind) commit(s) anyway (changes are stashed and reapplied)?"))
            {
                Write-LeprechaunInfo "Skipped $($row.Name)"
                continue
            }
            $pull += "--autostash"
        }

        Write-LeprechaunInfo "Pulling $($state.Behind) commit(s) into $($row.Name) ($($state.Branch))"
        $ErrorActionPreference = "Continue"
        & git -C $path @pull
        $pulled = $LASTEXITCODE -eq 0
        $ErrorActionPreference = "Stop"
        if (-not $pulled) { Write-LeprechaunFail "Could not pull $($row.Name). See git's output above" }
    }
}

# Recheck after changes, without fetching again.
if ($fix -or $update)
{
    foreach ($row in $rows) { $states[$row.Id] = Get-RowState $row $paths[$row.Id] $false }
    Write-LeprechaunInfo "After the changes:"
    Show-States ($rows | ForEach-Object { $states[$_.Id] })
}

$confirmedMoves = @()
foreach ($move in $deferredMoves)
{
    $why = "it is running this command"
    if ($move.IsActive) { $why = "it is the active instance" }
    if (Confirm-Leprechaun "Move $($move.Name) from $($move.From) to $($move.To)? It moves after this command exits, since $why. Close editors and terminals using it first")
    {
        $confirmedMoves += $move
    }
    else
    {
        Write-LeprechaunInfo "Left $($move.Name) at $($move.From)"
    }
}
if ($confirmedMoves.Count -gt 0)
{
    # Each move retries while something still holds the folder. Once the active instance has moved, its
    # Leprechaun-Build rebuilds the bin forwarders from the new path.
    $mover = ""
    foreach ($move in $confirmedMoves)
    {
        $from = $move.From -replace "'", "''"
        $to = $move.To -replace "'", "''"
        $rebuild = "`$false"
        if ($move.IsActive) { $rebuild = "`$true" }
        $mover += @"
Write-Host 'LeprechaunCLI:Leprechaun-Integrity[I]: Moving $from to $to'
New-Item -ItemType Directory -Force -Path (Split-Path -Parent '$to') | Out-Null
if (Test-Path -LiteralPath '$to') { Remove-Item -LiteralPath '$to' -Force }
`$moved = `$false
for (`$i = 0; `$i -lt 10 -and -not `$moved; `$i++)
{
    try { Move-Item -LiteralPath '$from' -Destination '$to' -ErrorAction Stop; `$moved = `$true }
    catch { Write-Host "LeprechaunCLI:Leprechaun-Integrity[W]: `$(`$_.Exception.Message) Retrying..." -ForegroundColor Yellow; Start-Sleep -Seconds 3 }
}
if (`$moved -and $rebuild)
{
    Write-Host 'LeprechaunCLI:Leprechaun-Integrity[I]: Moved. Rebuilding the bin forwarders'
    & '$to\Dispatch\Leprechaun-Build.ps1'
}
if (`$moved) { Write-Host 'LeprechaunCLI:Leprechaun-Integrity[I]: Done. Reopen editors at $to' }
else
{
    Write-Host 'LeprechaunCLI:Leprechaun-Integrity[E]: Could not move $from. Close whatever is using it (VS Code, terminals) and rerun leprechaun integrity --fix' -ForegroundColor Red
}

"@
    }
    $names = ($confirmedMoves | ForEach-Object { $_.Name }) -join ", "
    Start-LeprechaunDetached "Leprechaun: moving $names" $mover
    Write-LeprechaunInfo "$names move(s) in a new window once this command exits. cd out of $(($confirmedMoves | ForEach-Object { $_.From }) -join ' and ') first if you are in it"
}

$problems = @($states.Values | Where-Object { $_.Location -ne "Ok" -or $_.Behind -gt 0 })
if ($problems.Count -gt 0 -or $dataMisplaced)
{
    if (-not $fix -and @($problems | Where-Object { $_.Location -ne "Ok" }).Count -gt 0) { Write-LeprechaunInfo "Run leprechaun integrity --fix to move or clone repos and instances into place" }
    if (-not $update -and @($problems | Where-Object { $_.Behind -gt 0 }).Count -gt 0) { Write-LeprechaunInfo "Run leprechaun integrity --update to pull incoming changes" }
    exit 1
}
Write-LeprechaunInfo "All Leprechaun repos and instances are in place and up to date"
exit 0
