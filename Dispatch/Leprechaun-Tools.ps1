[OutputType([void])]
param
(
    # leprechaun tools <Powershell|CommandPrompt|Bash> [--include <Tool[]>] [--exclude <Tool[]>] [--dry-run] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-Tools
# leprechaun tools <Terminal> [--include <Tool[]>] [--exclude <Tool[]>] [--dry-run]
# -- Installs the tools Leprechaun recommends for the terminal you use, skipping any already on PATH.
# -- Terminals: Powershell (ps, pwsh), CommandPrompt (cmd), Bash. Only Powershell is supported for now.
# -- Tools, installed in this order (Ng needs Npm):
# --   Code     Visual Studio Code       winget Microsoft.VisualStudioCode
# --   Choco    Chocolatey               winget Chocolatey.Chocolatey
# --   OpenSSL  OpenSSL                  winget ShiningLight.OpenSSL.Light
# --   Npm      Node.js LTS and npm      winget OpenJS.NodeJS.LTS
# --   Ng       Angular CLI              npm install -g @angular/cli
# --   Dotnet   .NET 10 SDK              winget Microsoft.DotNet.SDK.10 (also when dotnet has no SDK, only runtimes)
# --   Java     Microsoft OpenJDK 21     winget Microsoft.OpenJDK.21
# -- Flags (tool names are case insensitive; separate them by spaces or commas, or repeat the flag):
# --   --include  only these tools
# --   --exclude  every tool but these (applied after --include)
# --   --dry-run  show what would be installed

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-Tools"

$tools = @(
    [pscustomobject]@{ Name = "Code"; Label = "Visual Studio Code"; Commands = @("code"); WingetId = "Microsoft.VisualStudioCode" },
    [pscustomobject]@{ Name = "Choco"; Label = "Chocolatey"; Commands = @("choco"); WingetId = "Chocolatey.Chocolatey" },
    [pscustomobject]@{ Name = "OpenSSL"; Label = "OpenSSL"; Commands = @("openssl"); WingetId = "ShiningLight.OpenSSL.Light" },
    [pscustomobject]@{ Name = "Npm"; Label = "Node.js LTS and npm"; Commands = @("node", "npm"); WingetId = "OpenJS.NodeJS.LTS" },
    [pscustomobject]@{ Name = "Ng"; Label = "Angular CLI"; Commands = @("ng"); NpmPackage = "@angular/cli" },
    [pscustomobject]@{ Name = "Dotnet"; Label = ".NET 10 SDK"; Commands = @("dotnet"); WingetId = "Microsoft.DotNet.SDK.10" },
    [pscustomobject]@{ Name = "Java"; Label = "Microsoft OpenJDK 21"; Commands = @("java"); WingetId = "Microsoft.OpenJDK.21" }
)
$toolNames = @($tools | ForEach-Object Name)

function Show-Usage
{
    Write-Host "Usage: leprechaun tools <Terminal> [--include <Tool[]>] [--exclude <Tool[]>] [--dry-run]"
    Write-Host "  Terminal    Powershell (ps, pwsh), CommandPrompt (cmd) or Bash. Only Powershell is supported for now"
    Write-Host "  Tools       $($toolNames -join ', ')"
    Write-Host "  --include   only install these tools"
    Write-Host "  --exclude   install every tool but these"
    Write-Host "  --dry-run   show what would be installed"
    Write-Host "  e.g. leprechaun tools powershell --exclude Java Choco"
}

# ARGUMENTS
$terminal = $null
$include = @()
$exclude = @()
$dryRun = $false
$listTarget = $null
foreach ($argument in $Arguments)
{
    if (-not $argument) { continue }
    switch -Regex ($argument)
    {
        '^(--help|-h|/\?)$' { Show-Usage; exit 0 }
        '^--include$' { $listTarget = "include"; continue }
        '^--exclude$' { $listTarget = "exclude"; continue }
        '^--dry-run$' { $listTarget = $null; $dryRun = $true; continue }
        '^-' {
            Write-LeprechaunFail "Unknown flag '$argument'. Run leprechaun tools --help"
            exit 1
        }
        default {
            if ($listTarget)
            {
                foreach ($name in ($argument -split ",") | Where-Object { $_ })
                {
                    $tool = $tools | Where-Object { $_.Name -eq $name.Trim() } | Select-Object -First 1
                    if (-not $tool)
                    {
                        Write-LeprechaunFail "Unknown tool '$name'. Known: $($toolNames -join ', ')"
                        exit 1
                    }
                    if ($listTarget -eq "include") { $include += $tool.Name } else { $exclude += $tool.Name }
                }
                continue
            }
            if ($terminal)
            {
                Write-LeprechaunFail "Unexpected argument '$argument'. Run leprechaun tools --help"
                exit 1
            }
            $terminal = switch -Regex ($argument.ToLowerInvariant())
            {
                '^(powershell|ps|pwsh)$' { "Powershell" }
                '^(commandprompt|cmd)$' { "CommandPrompt" }
                '^(bash|gitbash)$' { "Bash" }
                default { $null }
            }
            if (-not $terminal)
            {
                Write-LeprechaunFail "Unknown terminal '$argument'. Expected Powershell, CommandPrompt or Bash"
                exit 1
            }
        }
    }
}

if (-not $terminal)
{
    Show-Usage
    exit 1
}
if ($terminal -ne "Powershell")
{
    Write-LeprechaunFail "$terminal is not supported yet. Run leprechaun tools powershell"
    exit 1
}

$selected = @($tools | Where-Object { ($include.Count -eq 0 -or $include -contains $_.Name) -and $exclude -notcontains $_.Name })
if ($selected.Count -eq 0)
{
    Write-LeprechaunWarn "No tools left to install after --include and --exclude"
    exit 0
}

# Installers add to the machine and user PATH; reread both so the next check sees what was just installed.
function Update-SessionPath
{
    $env:Path = @(
        [Environment]::GetEnvironmentVariable("Path", "Machine"),
        [Environment]::GetEnvironmentVariable("Path", "User")
    ) -join ";"
}

function Test-Tool($Tool)
{
    foreach ($command in $Tool.Commands)
    {
        if (-not (Get-Command $command -ErrorAction SilentlyContinue)) { return $false }
    }
    # dotnet is also on PATH with runtimes only, which cannot build.
    if ($Tool.Name -eq "Dotnet")
    {
        $ErrorActionPreference = "Continue"
        $sdks = @(& dotnet --list-sdks 2>$null | Where-Object { $_ })
        return $sdks.Count -gt 0
    }
    $true
}

function Invoke-Native([string] $Command, [string[]] $CommandArguments)
{
    $ErrorActionPreference = "Continue"
    # Out-Host keeps the installer's output on screen instead of in this function's return value.
    & $Command @CommandArguments | Out-Host
    $LASTEXITCODE
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue) -and @($selected | Where-Object { $_.WingetId }).Count -gt 0)
{
    Write-LeprechaunFail "winget is not on PATH. Install App Installer from the Microsoft Store, then rerun"
    exit 1
}

Write-LeprechaunInfo "Checking $($selected.Count) tool(s): $(($selected | ForEach-Object Name) -join ', ')"
$installed = @(); $present = @(); $failed = @(); $pathPending = @()
foreach ($tool in $selected)
{
    if (Test-Tool $tool)
    {
        Write-LeprechaunInfo "$($tool.Name) ($($tool.Label)) is already installed"
        $present += $tool.Name
        continue
    }

    if ($tool.NpmPackage)
    {
        if (-not $dryRun -and -not (Get-Command npm -ErrorAction SilentlyContinue))
        {
            Write-LeprechaunFail "$($tool.Name) needs npm, which is not installed. Include Npm, or install Node.js first"
            $failed += $tool.Name
            continue
        }
        $command = "npm.cmd"
        $commandArguments = @("install", "--global", $tool.NpmPackage)
    }
    else
    {
        $command = "winget"
        $commandArguments = @("install", "--id", $tool.WingetId, "--exact", "--source", "winget",
            "--accept-package-agreements", "--accept-source-agreements")
    }

    if ($dryRun)
    {
        Write-LeprechaunInfo "[DRY] Would install $($tool.Name) ($($tool.Label)): $command $($commandArguments -join ' ')"
        $installed += $tool.Name
        continue
    }

    Write-LeprechaunInfo "Installing $($tool.Name) ($($tool.Label))"
    $exitCode = Invoke-Native $command $commandArguments
    Update-SessionPath
    if ($exitCode -ne 0)
    {
        Write-LeprechaunFail "Installing $($tool.Name) failed with exit code $exitCode"
        $failed += $tool.Name
        continue
    }
    $installed += $tool.Name
    if (-not (Test-Tool $tool)) { $pathPending += $tool.Name }
}

Write-Host ""
$verb = "Installed"; if ($dryRun) { $verb = "Would install" }
if ($present.Count -gt 0) { Write-LeprechaunInfo "Already installed: $($present -join ', ')" }
if ($installed.Count -gt 0) { Write-LeprechaunInfo "${verb}: $($installed -join ', ')" }
if ($pathPending.Count -gt 0) { Write-LeprechaunWarn "Not on PATH in this session yet: $($pathPending -join ', '). Open a new terminal (or refreshenv)" }
if ($failed.Count -gt 0)
{
    Write-LeprechaunFail "Failed: $($failed -join ', ')"
    exit 1
}
exit 0
