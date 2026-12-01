:: FnEtcResolveProjectModuleDefinition <OrgId> <SuiteId> <ProjectId> <ModuleId>
:: -- Resolves whether a project declares a module, in O(1) from the cache index
:: -- (ProjectModule[<OrgId>][<SuiteId>][<ProjectId>][<ModuleId>]). Without an index,
:: -- FnEtcDataProjectModuleDefinitions warns and the definition is found in the CSV.
:: -- Output:
:: --   Output_Resolved_ProjectModuleDefinitionModuleId                    (ModuleIdentifier) module identifier
:: --   Output_Resolved_ProjectModuleDefinitionProjectId                   (ProjectIdentifier) project identifier

@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: INPUT
SET "Input_OrgId=%~1"
SET "Input_SuiteId=%~2"
SET "Input_ProjectId=%~3"
SET "Input_ModuleId=%~4"

IF NOT DEFINED Input_OrgId CALL FnEtcLogError %~n0 "Missing required argument <OrgId>" & EXIT /B 1
IF NOT DEFINED Input_SuiteId CALL FnEtcLogError %~n0 "Missing required argument <SuiteId>" & EXIT /B 1
IF NOT DEFINED Input_ProjectId CALL FnEtcLogError %~n0 "Missing required argument <ProjectId>" & EXIT /B 1
IF NOT DEFINED Input_ModuleId CALL FnEtcLogError %~n0 "Missing required argument <ModuleId>" & EXIT /B 1

SET "Local_ModuleId="

:: CACHE
CALL FnEtcCacheGet ProjectModule "[%Input_OrgId%][%Input_SuiteId%][%Input_ProjectId%][%Input_ModuleId%]" && (
    SET "Local_ModuleId=!Output_Cache_ProjectModule!"
    GOTO RESOLVED
)

:: UNKNOWN: the definitions of this suite are indexed but this pair is not in them.
CALL FnEtcCacheGet ProjectModuleDefinitions "[%Input_OrgId%][%Input_SuiteId%]" && GOTO UNKNOWN

:: FALLBACK: no index, so read the definitions (warns once and reads the CSV).
CALL FnEtcDataProjectModuleDefinitions "%Input_OrgId%" "%Input_SuiteId%"
IF ERRORLEVEL 1 EXIT /B 1
CALL SET "Local_ProjectModules=%%Output_Data_ProjectModules_%Input_ProjectId%%%"
FOR %%M IN (!Local_ProjectModules!) DO (
    IF NOT DEFINED Local_ModuleId IF /I "%%M"=="%Input_ModuleId%" SET "Local_ModuleId=%%M"
)
IF NOT DEFINED Local_ModuleId GOTO UNKNOWN

:RESOLVED
CALL FnEtcLogDebug %~n0 "Resolved project module definition: [%Local_ModuleId%,%Input_ProjectId%]"
ENDLOCAL ^
    & SET "Output_Resolved_ProjectModuleDefinitionModuleId=%Local_ModuleId%" ^
    & SET "Output_Resolved_ProjectModuleDefinitionProjectId=%Input_ProjectId%"
EXIT /B 0

:UNKNOWN
CALL FnEtcLogError %~n0 "Failed to resolve project module definition for [%Input_ModuleId%,%Input_ProjectId%]"
ENDLOCAL ^
    & SET "Output_Resolved_ProjectModuleDefinitionModuleId=" ^
    & SET "Output_Resolved_ProjectModuleDefinitionProjectId="
EXIT /B 1
