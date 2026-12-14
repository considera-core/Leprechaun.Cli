:: Leprechaun-Index
:: leprechaun index
:: -- Rebuilds the cache index under C:\.leprechaun\Leprechaun.Cli\cache from the
:: -- CSVs under <root>\Data.
:: --
:: -- Every CSV value becomes a leaf file: the key Name[a][b] is written to
:: -- cache\Name\a\b.value. FnEtcCacheGet then resolves any key with one
:: -- file read, O(1), instead of scanning a file of key=value lines, O(n).
:: --
:: -- The index is deleted and rebuilt from scratch, so a row removed from a CSV
:: -- does not leave a stale leaf behind. Rerun after any edit under Data.
:: --
:: -- Requires a build (Leprechaun-Build) so the FnEtc* functions are on PATH.

@ECHO OFF
SETLOCAL EnableExtensions

:: Same root as FnEtcCacheGet, FnEtcCacheSet and FnEtcEnvGetCachePath.
SET "Local_IndexPath=C:\.leprechaun\Leprechaun.Cli\cache"
SET "Local_Failed="

WHERE /Q FnEtcCacheSet
IF ERRORLEVEL 1 (
    ECHO LeprechaunCLI:Leprechaun-Index[E]: FnEtcCacheSet is not on PATH. Run Leprechaun-Build first.
    EXIT /B 1
)

:: RESET
IF EXIST "%Local_IndexPath%" (
    CALL FnEtcLogInfo Leprechaun-Index "Removing the old index at %Local_IndexPath%"
    RD /S /Q "%Local_IndexPath%"
)
IF EXIST "%Local_IndexPath%" (
    CALL FnEtcLogError Leprechaun-Index "Could not remove the old index at %Local_IndexPath%"
    EXIT /B 1
)

:: ROOT DATA
CALL FnEtcLogInfo Leprechaun-Index "Indexing Functions.csv"
CALL FnEtcDataFunctions --index
IF ERRORLEVEL 1 SET "Local_Failed=%Local_Failed% Functions.csv"

CALL FnEtcLogInfo Leprechaun-Index "Indexing Modules.csv"
CALL FnEtcDataModules --index
IF ERRORLEVEL 1 SET "Local_Failed=%Local_Failed% Modules.csv"

CALL FnEtcLogInfo Leprechaun-Index "Indexing Organizations.csv"
CALL FnEtcDataOrganizations --index
IF ERRORLEVEL 1 SET "Local_Failed=%Local_Failed% Organizations.csv"

:: ORGANIZATION DATA
:: The list is expanded when this line is parsed, so the nested readers can overwrite
:: Output_Data_Orgs without changing what is iterated.
:: The loop variables are x, y and z on purpose. A FOR variable stays visible inside
:: the FOR bodies of every script called from its loop, and the readers' bodies hold
:: CALL SET "...=%%Output_...%%" lines, so a loop variable named O (or L) here would
:: be substituted into those lines and corrupt the values being indexed.
FOR %%x IN (%Output_Data_Orgs%) DO CALL :ORGANIZATION "%%x"

:: SUMMARY
SET "Local_Leaves=0"
IF EXIST "%Local_IndexPath%" FOR /R "%Local_IndexPath%" %%F IN (*.value) DO SET /A Local_Leaves+=1

IF DEFINED Local_Failed (
    CALL FnEtcLogError Leprechaun-Index "Indexed %Local_Leaves% keys into %Local_IndexPath%, but failed for:%Local_Failed%"
    EXIT /B 1
)
CALL FnEtcLogInfo Leprechaun-Index "Indexed %Local_Leaves% keys into %Local_IndexPath%"
EXIT /B 0

:: ORGANIZATION <OrgId>
:ORGANIZATION
    CALL FnEtcLogInfo Leprechaun-Index "Indexing suites of %~1"
    CALL FnEtcDataSuites "%~1" --index
    IF ERRORLEVEL 1 SET "Local_Failed=%Local_Failed% %~1/Suites.csv" & EXIT /B 0
    FOR %%y IN (%Output_Data_Suites%) DO CALL :SUITE "%~1" "%%y"
    EXIT /B 0

:: SUITE <OrgId> <SuiteId>
:SUITE
    CALL FnEtcLogInfo Leprechaun-Index "Indexing projects of %~1/%~2"
    CALL FnEtcDataProjects "%~1" "%~2" --index
    IF ERRORLEVEL 1 SET "Local_Failed=%Local_Failed% %~1/%~2/Projects.csv" & EXIT /B 0

    :: Every project gets dependency keys, empty ones included, so a project with no
    :: dependencies is a cache hit rather than a miss.
    FOR %%z IN (%Output_Data_Projects%) DO (
        CALL FnEtcDataProjectDependencies "%~1" "%~2" "%%z" --index
        IF ERRORLEVEL 1 CALL SET "Local_Failed=%%Local_Failed%% %~1/%~2/%%z/Projects.Dependencies.csv"
    )

    CALL FnEtcLogInfo Leprechaun-Index "Indexing module definitions of %~1/%~2"
    CALL FnEtcDataProjectModuleDefinitions "%~1" "%~2" --index
    IF ERRORLEVEL 1 SET "Local_Failed=%Local_Failed% %~1/%~2/Modules.Definitions.csv"
    EXIT /B 0
