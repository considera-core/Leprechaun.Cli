:: Leprechaun-List
:: leprechaun list <Orgs|Suites|Projects|Modules> [<OrgId> [<SuiteId> [<ProjectId>]]]
:: -- Prints organizations, suites, projects or modules from the Data CSVs for reference. See Leprechaun-List.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-List.ps1" %*
EXIT /B %ERRORLEVEL%
