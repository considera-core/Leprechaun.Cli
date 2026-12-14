[OutputType([void])]
param
(
    [switch] $DryRun
)

$ErrorActionPreference = "Stop"

# The install root holds the generated shortcuts (bin), the cache index (cache) and the PATH backups.
# The build writes bin straight here, so no symbolic links (and no elevation) are needed.
# Same root as FnExternalBootstrapShortcuts, Leprechaun-Clean and the cache functions.
$installPath = "C:\.leprechaun\Leprechaun.Cli"
$binPath = Join-Path $installPath "bin"
$userPathBackupPath = Join-Path $installPath ("Backup_User_PATH_{0}.txt" -f (Get-Date -Format "yyyyMMdd-HHmmss"))

Write-Host "Leprechaun-Install: Installing Leprechaun CLI into $installPath"
if (-not (Test-Path $installPath))
{
    if ($DryRun)
    {
        Write-Host "Leprechaun-Install: [DRY] Would create directory at $installPath"
    }
    else
    {
        New-Item -ItemType Directory -Path $installPath | Out-Null
        Write-Host "Leprechaun-Install: Created directory at $installPath"
    }
}

Write-Host "Leprechaun-Install: Building Leprechaun CLI into $binPath"
& "$PSScriptRoot\Leprechaun-Build.ps1" -DryRun:$DryRun
if (-not $DryRun -and -not (Test-Path -Path $binPath -PathType Container))
{
    Write-Host "Leprechaun-Install: FAILED! The build did not create $binPath"
    exit 1
}
Write-Host "Leprechaun-Install: Build complete"

Write-Host "Leprechaun-Install: Backing up PATH"
$currentPath = [System.Environment]::GetEnvironmentVariable("PATH", [System.EnvironmentVariableTarget]::User)
if ($DryRun)
{
    Write-Host "Leprechaun-Install: [DRY] Would back up PATH to $userPathBackupPath"
}
else
{
    Set-Content -Path $userPathBackupPath -Value $currentPath
    Write-Host "Leprechaun-Install: Backed up PATH to $userPathBackupPath"
}

Write-Host "Leprechaun-Install: Adding $binPath to user PATH"
& "$PSScriptRoot\Leprechaun-AddAndRebuildPath.ps1" -LinkPath $binPath -DryRun:$DryRun

if ($DryRun)
{
    Write-Host "Leprechaun-Install: [DRY] Skipping environment refresh and verification"
    return
}

Write-Host "Leprechaun-Install: Refreshing environment"
$env:PATH = @(
    [Environment]::GetEnvironmentVariable("Path", "Machine"),
    [Environment]::GetEnvironmentVariable("Path", "User")
) -join ";"

Write-Host "Leprechaun-Install: Installation complete"
Write-Host "Leprechaun-Install: Verifying test scripts"
& Leprechaun-Verify-Bat
& Leprechaun-Verify-Ps1
Write-Host "Leprechaun-Install: Verification complete"
