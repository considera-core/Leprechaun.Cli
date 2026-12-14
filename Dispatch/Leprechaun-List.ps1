[OutputType([void])]
param
(
    # leprechaun list <Orgs|Suites|Projects|Modules> [<OrgId> [<SuiteId> [<ProjectId>]]] [--help]
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]] $Arguments
)

# Leprechaun-List
# leprechaun list <Kind> [<OrgId> [<SuiteId> [<ProjectId>]]]
# -- Prints the data under .\Data for reference. Reads the CSVs directly, so it needs no index or build.
# -- Kinds (case insensitive):
# --   orgs     (o, org, organizations)  every organization with its suite count
# --   suites   (s, suite)               the suites of every organization, or of <OrgId>
# --   projects (p, proj, projs)         the projects of every suite, of <OrgId> or of <OrgId> <SuiteId>, with
# --                                     whether each one exists on disk
# --   modules  (m, mod, mods)           every module with its actions; with <OrgId> [<SuiteId> [<ProjectId>]]
# --                                     the modules each of those projects enables (Modules.Definitions.csv)

$ErrorActionPreference = "Stop"
. "$PSScriptRoot\_Leprechaun-Common.ps1"
Set-LeprechaunLogName "Leprechaun-List"

function Show-Usage
{
    Write-Host "Usage: leprechaun list <Kind> [<OrgId> [<SuiteId> [<ProjectId>]]]"
    Write-Host "  orgs     | o | org | organizations   organizations"
    Write-Host "  suites   | s | suite                 suites (of <OrgId>)"
    Write-Host "  projects | p | proj | projs          projects (of <OrgId> [<SuiteId>])"
    Write-Host "  modules  | m | mod | mods            modules and their actions, or the modules enabled per"
    Write-Host "                                       project of <OrgId> [<SuiteId> [<ProjectId>]]"
}

# ARGUMENTS
$positionals = @($Arguments | Where-Object { $_ })
if ($positionals.Count -eq 0 -or $positionals[0] -match '^(--help|-h|/\?)$')
{
    Show-Usage
    if ($positionals.Count -eq 0) { exit 1 } else { exit 0 }
}
$kind = switch -Regex ($positionals[0].ToLowerInvariant())
{
    '^(o|org|orgs|organization|organizations)$' { "orgs" }
    '^(s|suite|suites)$' { "suites" }
    '^(p|proj|projs|project|projects)$' { "projects" }
    '^(m|mod|mods|module|modules)$' { "modules" }
    default { $null }
}
if (-not $kind)
{
    Write-LeprechaunFail "Unknown kind '$($positionals[0])'. Run leprechaun list --help"
    exit 1
}
$orgFilter = $null; $suiteFilter = $null; $projectFilter = $null
if ($positionals.Count -gt 1) { $orgFilter = $positionals[1] }
if ($positionals.Count -gt 2) { $suiteFilter = $positionals[2] }
if ($positionals.Count -gt 3) { $projectFilter = $positionals[3] }

function Show-Table($Rows, [string] $Empty)
{
    $rows = @($Rows)
    if ($rows.Count -eq 0) { Write-LeprechaunWarn $Empty; return }
    $rows | Format-Table -AutoSize -Wrap | Out-String -Width 4096 | ForEach-Object { $_.TrimEnd() } | Write-Host
    Write-Host ""
}

# Narrows to the organizations and suites the filters name, failing on a filter that matches nothing.
function Select-Organizations
{
    $orgs = @(Get-LeprechaunOrganizations)
    if (-not $orgFilter) { return $orgs }
    $match = @($orgs | Where-Object { $_.Id -eq $orgFilter -or $_.Identifier -eq $orgFilter })
    if ($match.Count -eq 0)
    {
        Write-LeprechaunFail "No organization '$orgFilter'. Known: $(($orgs | ForEach-Object Id) -join ', ')"
        exit 1
    }
    $match
}

function Select-Suites($Organization)
{
    $suites = @(Get-LeprechaunSuites $Organization)
    if (-not $suiteFilter) { return $suites }
    $match = @($suites | Where-Object { $_.Id -eq $suiteFilter -or $_.Identifier -eq $suiteFilter })
    if ($match.Count -eq 0)
    {
        Write-LeprechaunFail "No suite '$suiteFilter' in $($Organization.Id). Known: $(($suites | ForEach-Object Id) -join ', ')"
        exit 1
    }
    $match
}

switch ($kind)
{
    "orgs" {
        $rows = foreach ($org in Select-Organizations)
        {
            [pscustomobject]@{
                Id          = $org.Id
                Identifier  = $org.Identifier
                Name        = $org.Name
                Suites      = @(Get-LeprechaunSuites $org).Count
                RootPath    = $org.RootPath
                Description = $org.Description
            }
        }
        Show-Table $rows "No organizations in Data\Organizations.csv"
    }

    "suites" {
        $rows = foreach ($org in Select-Organizations)
        {
            foreach ($suite in Select-Suites $org)
            {
                [pscustomobject]@{
                    Org         = $org.Id
                    Id          = $suite.Id
                    Identifier  = $suite.Identifier
                    Name        = $suite.Name
                    Active      = $suite.Active
                    Projects    = @(Get-LeprechaunProjects $org $suite).Count
                    Path        = $suite.Path
                    Description = $suite.Description
                }
            }
        }
        Show-Table $rows "No suites found"
    }

    "projects" {
        $rows = foreach ($org in Select-Organizations)
        {
            foreach ($suite in Select-Suites $org)
            {
                foreach ($project in Get-LeprechaunProjects $org $suite)
                {
                    if ($projectFilter -and $project.Id -ne $projectFilter) { continue }
                    [pscustomobject]@{
                        Org         = $org.Id
                        Suite       = $suite.Id
                        Id          = $project.Id
                        Identifier  = $project.Identifier
                        Framework   = $project.Framework
                        Type        = $project.Type
                        Home        = $project.HomeBranch
                        Exists      = [bool]($project.Path -and (Test-Path -LiteralPath $project.Path))
                        Path        = $project.Path
                        Description = $project.Description
                    }
                }
            }
        }
        Show-Table $rows "No projects found"
    }

    "modules" {
        $functions = @(Read-LeprechaunCsv (Join-Path $LeprechaunDataRoot "Functions.csv"))
        $modules = @(Read-LeprechaunCsv (Join-Path $LeprechaunDataRoot "Modules.csv") | ForEach-Object { $_.ModuleIdentifier })

        if (-not $orgFilter)
        {
            $rows = foreach ($module in $modules)
            {
                $actions = @($functions | Where-Object { $_.FunctionModule -eq $module })
                [pscustomobject]@{
                    Module  = $module
                    Levels  = (@($actions | ForEach-Object FunctionLevel | Sort-Object -Unique) -join ", ")
                    Actions = (@($actions | ForEach-Object FunctionAction) -join ", ")
                }
            }
            Show-Table $rows "No modules in Data\Modules.csv"
            Write-Host "Run leprechaun list modules <OrgId> [<SuiteId> [<ProjectId>]] for the modules each project enables."
            break
        }

        $rows = foreach ($org in Select-Organizations)
        {
            foreach ($suite in Select-Suites $org)
            {
                $definitions = @(Get-LeprechaunModuleDefinitions $org $suite)
                foreach ($project in Get-LeprechaunProjects $org $suite)
                {
                    if ($projectFilter -and $project.Id -ne $projectFilter) { continue }
                    $enabled = @($definitions | Where-Object { $_.ProjectId -eq $project.Id } | ForEach-Object ModuleId)
                    [pscustomobject]@{
                        Org      = $org.Id
                        Suite    = $suite.Id
                        Project  = $project.Id
                        Modules  = ($enabled -join ", ")
                        Disabled = (@($modules | Where-Object { $enabled -notcontains $_ }) -join ", ")
                    }
                }
            }
        }
        Show-Table $rows "No projects found"
    }
}
exit 0
