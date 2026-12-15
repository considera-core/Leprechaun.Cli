[OutputType([void])]
param
(
    # leprechaun version [--offline] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Version
# leprechaun version [--offline]
# -- Prints the version of each Leprechaun repo (Bff, Cli, Gui, Proxy) and whether it is available to use.
# -- Versions are the release tags each repo's publish workflow creates (see release/release.cjs):
# --   Local    the newest tag reachable from the checked out commit (git describe)
# --   Latest   the newest stable tag on origin (git ls-remote), or the newest local one with --offline
# --   Status   Available, Update available (Local is older than Latest), Unreleased (no tags yet),
# --            Missing (not cloned; see leprechaun integrity --fix)
# --   Ready    Running or Stopped for the apps (their port). For the CLI: Built when the bin forwarders route to
# --            this copy, Other instance when they route to another one (see leprechaun instances), else Not built
# -- Fetches tags first so Local is current; --offline skips the network entirely.

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Version"

$offline = $false
foreach ($argument in $Arguments)
{
    switch -Regex ($argument)
    {
        '^(--help|-h|/\?)$' {
            Write-Host "Usage: leprechaun version [--offline]"
            Write-Host "  --offline   do not fetch tags or read origin; Latest is the newest local tag"
            exit 0
        }
        '^--offline$' { $offline = $true; continue }
        default {
            Write-LeprechaunFail "Unknown argument '$argument'. Run leprechaun version --help"
            exit 1
        }
    }
}

$repos = Get-LeprechaunRepos
$paths = Find-LeprechaunRepoPaths $repos

$rows = foreach ($repo in $repos)
{
    $path = $paths[$repo.Id]
    $local = $null
    $tags = @()

    if ($path)
    {
        if (-not $offline) { Invoke-LeprechaunGit $path @("fetch", "--quiet", "--tags", "origin") | Out-Null }
        $described = Invoke-LeprechaunGit $path @("describe", "--tags", "--abbrev=0")
        if ($described.ExitCode -eq 0) { $local = ConvertTo-LeprechaunVersion $described.Text }
        $tags = (Invoke-LeprechaunGit $path @("tag", "-l")).Lines
    }
    if (-not $offline)
    {
        # Origin is the truth for Latest; a missing repo is read from its clone url.
        $remote = "origin"
        if (-not $path) { $remote = $repo.Url }
        $listed = Invoke-LeprechaunGit $path @("ls-remote", "--tags", "--refs", $remote)
        if ($listed.ExitCode -eq 0) { $tags = @($listed.Lines | ForEach-Object { ($_ -split "refs/tags/", 2)[1] }) }
    }
    $latest = Select-LeprechaunLatestVersion $tags

    $status = "Available"
    if (-not $path) { $status = "Missing" }
    elseif (-not $latest -and -not $local) { $status = "Unreleased" }
    elseif ($latest -and -not $local) { $status = "Update available" }
    elseif ($latest -and ($local.Core -lt $latest.Core -or ($local.Core -eq $latest.Core -and -not $local.IsStable))) { $status = "Update available" }

    $ready = ""
    if ($repo.Id -eq "cli")
    {
        # Built means the bin forwarders route to this copy of the CLI; otherwise another instance is the base.
        $active = Get-LeprechaunActiveInstance
        $ready = "Not built"
        if ($active -and $active.TrimEnd("\") -eq $LeprechaunCliRoot.TrimEnd("\")) { $ready = "Built" }
        elseif ($active) { $ready = "Other instance" }
    }
    elseif ($repo.Port)
    {
        $ready = "Stopped"
        if (Test-LeprechaunListening $repo.Port) { $ready = "Running" }
    }

    $localText = "-"; if ($local) { $localText = $local.Tag }
    $latestText = "-"; if ($latest) { $latestText = $latest.Tag }
    $pathText = "-"; if ($path) { $pathText = $path }
    [pscustomobject]@{
        Repo   = $repo.Name
        Local  = $localText
        Latest = $latestText
        Status = $status
        Ready  = $ready
        Path   = $pathText
    }
}

$rows | Format-Table -AutoSize | Out-String -Width 4096 | ForEach-Object { $_.TrimEnd() } | Write-Host
Write-Host ""

$missing = @($rows | Where-Object { $_.Status -eq "Missing" })
$outdated = @($rows | Where-Object { $_.Status -eq "Update available" })
if ($missing.Count -gt 0) { Write-LeprechaunWarn "Missing: $(($missing | ForEach-Object Repo) -join ', '). Run leprechaun integrity --fix to clone them" }
if ($outdated.Count -gt 0) { Write-LeprechaunWarn "Outdated: $(($outdated | ForEach-Object Repo) -join ', '). Run leprechaun integrity --update" }
if ($missing.Count -gt 0) { exit 1 }
exit 0
