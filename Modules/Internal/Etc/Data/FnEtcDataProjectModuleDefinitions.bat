:: FnEtcDataProjectModuleDefinitions <OrgId> <SuiteId> [--index]
:: -- Reads the module definitions of a suite from the cache index. When the index is missing,
:: -- warns and reads Modules.Definitions.csv instead. With --index, reads the CSV and writes
:: -- every value into the cache index (see Leprechaun-Index).
:: -- Output:
:: --   Output_Data_ProjectModuleDefinitions         (Pair[]) space separated project:module pairs
:: --   Output_Data_ProjectModuleDefinitionsSuiteId  (FK) the suite these were read for
:: --   Output_Data_ProjectModules_<ProjectId>       (ModuleIdentifier[]) modules that project declares (leading space)
:: -- Cache keys:
:: --   ProjectModuleDefinitions[<OrgId>][<SuiteId>],
:: --   ProjectModules[<OrgId>][<SuiteId>][<ProjectId>],
:: --   ProjectModule[<OrgId>][<SuiteId>][<ProjectId>][<ModuleId>]   (lookup used by FnEtcResolveProjectModuleDefinition)

@ECHO OFF

:: Config inputs
SET "Input_OrgId=%~1"
IF NOT DEFINED Input_OrgId (
    CALL FnEtcLogError %~n0 "Missing required argument ^<OrgId^>"
    EXIT /B 1
)

SET "Input_SuiteId=%~2"
IF NOT DEFINED Input_SuiteId (
    CALL FnEtcLogError %~n0 "Missing required argument ^<SuiteId^>"
    EXIT /B 1
)

SET "Local_DefinitionsIndexMode="
IF /I "%~3"=="--index" SET "Local_DefinitionsIndexMode=1"

:: Clear existing
CALL FnEtcLogDebug %~n0 "Clearing existing data..."
FOR /F "delims==" %%V IN ('SET Output_Data_ProjectModuleDefinition 2^>NUL') DO SET "%%V="
FOR /F "delims==" %%V IN ('SET Output_Data_ProjectModules_ 2^>NUL') DO SET "%%V="
CALL FnEtcLogDebug %~n0 "Cleared existing data."

IF DEFINED Local_DefinitionsIndexMode GOTO CSV

:: CACHE
:: The pairs hold every definition, so the per project lists are rebuilt from them in memory.
CALL FnEtcCacheGet ProjectModuleDefinitions "[%Input_OrgId%][%Input_SuiteId%]" || (CALL FnEtcCacheMiss %~n0 "Modules.Definitions.csv" & GOTO CSV)
SET "Output_Data_ProjectModuleDefinitions=%Output_Cache_ProjectModuleDefinitions%"
FOR %%P IN (%Output_Data_ProjectModuleDefinitions%) DO CALL :FROMCACHE "%%P"
GOTO VERIFY

:: FROMCACHE <ProjectId:ModuleId>
:: Kept out of a FOR body: a caller's FOR variable named O would otherwise be
:: substituted into %Output_Data_ProjectModules_...% here.
:FROMCACHE
    FOR /F "tokens=1,2 delims=:" %%a IN ("%~1") DO (
        SET "Local_PairProject=%%a"
        SET "Local_PairModule=%%b"
    )
    CALL SET "Output_Data_ProjectModules_%Local_PairProject%=%%Output_Data_ProjectModules_%Local_PairProject%%% %Local_PairModule%"
    SET "Local_PairProject="
    SET "Local_PairModule="
    EXIT /B 0

:CSV
:: Resolve source
CALL FnEtcLogDebug %~n0 "Resolving data path..."
CALL FnEtcEnvGetDataPath
CALL FnEtcLogDebug %~n0 "Resolved data path (Output_Env_DataPath): %Output_Env_DataPath%"

CALL FnEtcLogDebug %~n0 "Resolving source suite..."
CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
IF ERRORLEVEL 1 SET "Local_DefinitionsIndexMode=" & EXIT /B 1
CALL FnEtcLogDebug %~n0 "Resolved source suite (Output_Resolved_SuiteId): %Output_Resolved_SuiteId%"
CALL FnEtcResolveOrganization "%Input_OrgId%"
IF ERRORLEVEL 1 SET "Local_DefinitionsIndexMode=" & EXIT /B 1
CALL FnEtcLogDebug %~n0 "Resolved source organization (Output_Resolved_OrgId): %Output_Resolved_OrgId%"

:: Verify source
CALL FnEtcLogDebug %~n0 "Verifying data path..."
SET "Local_DataFile=%Output_Env_DataPath%\Organizations\%Output_Resolved_OrgIdentifier%\%Output_Resolved_SuiteIdentifier%\Modules.Definitions.csv"
IF NOT EXIST "%Local_DataFile%" (
    CALL FnEtcLogError %~n0 "Modules.Definitions.csv not found at %Local_DataFile%"
    SET "Local_DefinitionsIndexMode="
    EXIT /B 1
)
CALL FnEtcLogDebug %~n0 "Verified data file (Local_DataFile): %Local_DataFile%"

:: Map to output
CALL FnEtcLogDebug %~n0 "Mapping data..."
FOR /F "usebackq skip=1 tokens=1-2 delims=, eol=#" %%a IN ("%Local_DataFile%") DO (
    CALL SET "Output_Data_ProjectModuleDefinitions=%%Output_Data_ProjectModuleDefinitions%% %%a:%%b"
    CALL SET "Output_Data_ProjectModules_%%a=%%Output_Data_ProjectModules_%%a%% %%b"
    IF DEFINED Local_DefinitionsIndexMode CALL FnEtcCacheSet "ProjectModule[%Input_OrgId%][%Input_SuiteId%][%%a][%%b]" "%%b"
    CALL FnEtcLogDebug %~n0 "Mapped (Output_Data_ProjectModules_%%a): %%Output_Data_ProjectModules_%%a%%"
)
CALL FnEtcLogDebug %~n0 "Mapped data."

:: Trim leading list separator
IF DEFINED Output_Data_ProjectModuleDefinitions SET "Output_Data_ProjectModuleDefinitions=%Output_Data_ProjectModuleDefinitions:~1%"

IF DEFINED Local_DefinitionsIndexMode (
    CALL FnEtcCacheSet "ProjectModuleDefinitions[%Input_OrgId%][%Input_SuiteId%]" "%Output_Data_ProjectModuleDefinitions%"
    FOR /F "tokens=1* delims==" %%V IN ('SET Output_Data_ProjectModules_ 2^>NUL') DO CALL :WRITEPROJECT "%%V" "%%W"
)

:VERIFY
IF NOT DEFINED Output_Data_ProjectModuleDefinitions (
    CALL FnEtcLogWarning %~n0 "No module definitions found for %Input_OrgId%/%Input_SuiteId%"
    SET "Local_DefinitionsIndexMode="
    EXIT /B 1
)

SET "Output_Data_ProjectModuleDefinitionsSuiteId=%Input_SuiteId%"
SET "Local_DefinitionsIndexMode="
EXIT /B 0

:: WRITEPROJECT <Output_Data_ProjectModules_<ProjectId>> <Modules>
:WRITEPROJECT
    SET "Local_Var=%~1"
    SET "Local_Modules=%~2"
    CALL FnEtcCacheSet "ProjectModules[%Input_OrgId%][%Input_SuiteId%][%Local_Var:Output_Data_ProjectModules_=%]" "%Local_Modules:~1%"
    SET "Local_Var="
    SET "Local_Modules="
    EXIT /B 0
