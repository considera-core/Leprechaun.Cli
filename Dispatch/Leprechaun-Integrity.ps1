[OutputType([void])]
param
(
    # leprechaun integrity [--fix] [--update] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Integrity
# leprechaun integrity [--fix] [--update]
# -- Checks each Leprechaun repo (Bff, Cli, Gui, Proxy):
# --   Location  Ok when it lives at <drive>\Environments\Considera\Dev\Leprechaun\<Repo> (from the lpre organization
# --             and suite data), Misplaced when it was found elsewhere, Missing when it was not found at all
# --   Tree      Clean, or Dirty with its count of uncommitted changes
# --   Sync      after a fetch: Up to date, Behind N (incoming changes), Ahead N, Diverged, No upstream
# -- Flags:
# --   --fix     moves misplaced repos to their expected path and clones missing ones there. The CLI itself is
# --             moved last, after confirmation, by a new window once this one has finished, which then rebuilds
# --             the bin forwarders so they point at the new path.
# --   --update  fast forward pulls every repo that is behind. A dirty repo asks first, then pulls with
# --             --autostash so its changes are kept.
# -- Exits 1 while anything is missing, misplaced or behind.

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Integrity"

$fix = $false
$update = $false
foreach ($argument in $Arguments)
{
    switch -Regex ($argument)
    {
        '^(--help|-h|/\?)$' {
            Write-Host "Usage: leprechaun integrity [--fix] [--update]"
            Write-Host "  --fix      move misplaced repos to the right place and clone missing ones"
            Write-Host "  --update   pull repos with incoming changes (asks first when a repo is dirty)"
            exit 0
        }
        '^--fix$' { $fix = $true; continue }
        '^--update$' { $update = $true; continue }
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

function Get-RepoState($Repo, [string] $Path, [bool] $Fetch)
{
    Get-LeprechaunRepoState $Repo.Name $Repo.ExpectedPath $Path $Fetch
}

function Show-States($States)
{
    $States | Select-Object Repo, Location, Branch, Tree, Sync, Path |
        Format-Table -AutoSize | Out-String -Width 4096 | ForEach-Object { $_.TrimEnd() } | Write-Host
    Write-Host ""
}

$repos = Get-LeprechaunRepos
$paths = Find-LeprechaunRepoPaths $repos
$states = @{}
foreach ($repo in $repos) { $states[$repo.Id] = Get-RepoState $repo $paths[$repo.Id] $true }
Show-States ($repos | ForEach-Object { $states[$_.Id] })

foreach ($repo in $repos)
{
    $state = $states[$repo.Id]
    if ($state.Location -ne "Ok") { Write-LeprechaunWarn "$($repo.Name) belongs at $($repo.ExpectedPath)" }
    if ($state.Remote -and $state.Remote -notmatch ([regex]::Escape($repo.Name) + '(\.git)?$'))
    {
        Write-LeprechaunWarn "$($repo.Name) has origin $($state.Remote), which does not look like $($repo.Name)"
    }
}

# FIX
$cliMove = $null
if ($fix)
{
    foreach ($repo in $repos)
    {
        $state = $states[$repo.Id]
        $target = $repo.ExpectedPath
        if ($state.Location -eq "Ok") { continue }

        if ((Test-Path -LiteralPath $target) -and @(Get-ChildItem -LiteralPath $target -Force).Count -gt 0)
        {
            Write-LeprechaunFail "Cannot fix $($repo.Name): $target already exists and is not empty"
            continue
        }

        if ($state.Location -eq "Missing")
        {
            Write-LeprechaunInfo "Cloning $($repo.Url) into $target"
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            $ErrorActionPreference = "Continue"
            & git clone $repo.Url $target
            $cloned = $LASTEXITCODE -eq 0
            $ErrorActionPreference = "Stop"
            if (-not $cloned) { Write-LeprechaunFail "Could not clone $($repo.Url)"; continue }
            $paths[$repo.Id] = $target
            continue
        }

        # Misplaced
        $source = $paths[$repo.Id]
        if ((Split-Path -Qualifier $source) -ne (Split-Path -Qualifier $target))
        {
            Write-LeprechaunFail "Cannot move $($repo.Name) across drives ($source -> $target). Move it yourself"
            continue
        }
        if ($repo.Id -eq "cli")
        {
            # This script runs from the CLI, so it cannot move itself; a new window does once this one exits.
            $cliMove = [pscustomobject]@{ From = $source; To = $target }
            continue
        }
        if ($repo.Port -and (Test-LeprechaunListening $repo.Port))
        {
            Write-LeprechaunFail "Cannot move $($repo.Name): it is running on port $($repo.Port). Stop it first"
            continue
        }

        Write-LeprechaunInfo "Moving $($repo.Name) from $source to $target"
        try
        {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $target) | Out-Null
            if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force }
            Move-Item -LiteralPath $source -Destination $target
            $paths[$repo.Id] = $target
        }
        catch
        {
            Write-LeprechaunFail "Could not move $($repo.Name) ($($_.Exception.Message)). Close anything using $source (editors, terminals, running apps) and retry"
        }
    }
}

# UPDATE
if ($update)
{
    foreach ($repo in $repos)
    {
        $path = $paths[$repo.Id]
        if (-not $path) { continue }
        # Refresh, since --fix may have moved or cloned it; the fetch above is still current.
        $state = Get-RepoState $repo $path $false
        $states[$repo.Id] = $state
        if ($state.Behind -eq 0) { continue }
        if ($state.Ahead -gt 0)
        {
            Write-LeprechaunFail "$($repo.Name) has diverged from its upstream (+$($state.Ahead) -$($state.Behind)). Rebase or merge it yourself"
            continue
        }

        $pull = @("pull", "--ff-only")
        if ($state.Changes -gt 0)
        {
            if (-not (Confirm-Leprechaun "$($repo.Name) has $($state.Changes) uncommitted change(s). Pull $($state.Behind) commit(s) anyway (changes are stashed and reapplied)?"))
            {
                Write-LeprechaunInfo "Skipped $($repo.Name)"
                continue
            }
            $pull += "--autostash"
        }

        Write-LeprechaunInfo "Pulling $($state.Behind) commit(s) into $($repo.Name) ($($state.Branch))"
        $ErrorActionPreference = "Continue"
        & git -C $path @pull
        $pulled = $LASTEXITCODE -eq 0
        $ErrorActionPreference = "Stop"
        if (-not $pulled) { Write-LeprechaunFail "Could not pull $($repo.Name). See git's output above" }
    }
}

# Recheck after changes, without fetching again.
if ($fix -or $update)
{
    foreach ($repo in $repos) { $states[$repo.Id] = Get-RepoState $repo $paths[$repo.Id] $false }
    Write-LeprechaunInfo "After the changes:"
    Show-States ($repos | ForEach-Object { $states[$_.Id] })
}

if ($cliMove)
{
    $question = "Move Leprechaun.Cli from $($cliMove.From) to $($cliMove.To)? Close editors and terminals using it first"
    if (Confirm-Leprechaun $question)
    {
        $from = $cliMove.From -replace "'", "''"
        $to = $cliMove.To -replace "'", "''"
        # Only rebuild when the bin forwarders route to this copy; another picked instance (see leprechaun
        # instances) stays the base.
        $active = Get-LeprechaunActiveInstance
        $rebuild = "`$false"
        if ($active -and $active.TrimEnd("\") -eq $cliMove.From.TrimEnd("\")) { $rebuild = "`$true" }
        # Retries while something still holds the folder, then rebuilds the bin forwarders from the new path.
        $mover = @"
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
        Start-LeprechaunDetached "Leprechaun: moving Leprechaun.Cli" $mover
        Write-LeprechaunInfo "Leprechaun.Cli moves in a new window once this command exits. cd out of $($cliMove.From) first if you are in it"
    }
    else
    {
        Write-LeprechaunInfo "Left Leprechaun.Cli at $($cliMove.From)"
    }
}

$problems = @($states.Values | Where-Object { $_.Location -ne "Ok" -or $_.Behind -gt 0 })
if ($problems.Count -gt 0)
{
    if (-not $fix -and @($problems | Where-Object { $_.Location -ne "Ok" }).Count -gt 0) { Write-LeprechaunInfo "Run leprechaun integrity --fix to move or clone repos into place" }
    if (-not $update -and @($problems | Where-Object { $_.Behind -gt 0 }).Count -gt 0) { Write-LeprechaunInfo "Run leprechaun integrity --update to pull incoming changes" }
    exit 1
}
Write-LeprechaunInfo "All Leprechaun repos are in place and up to date"
exit 0
