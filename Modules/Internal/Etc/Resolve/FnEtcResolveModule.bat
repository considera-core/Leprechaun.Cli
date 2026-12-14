:: FnEtcResolveModule <ModuleId>
:: -- Resolves a module in O(1) from the cache index (ModuleId[<ModuleId>]). Without an
:: -- index, FnEtcDataModules warns and the module is found in Modules.csv.
:: -- Output:
:: --   Output_Resolved_ModuleId         (ModuleIdentifier) module identifier

@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: Config inputs
SET "Input_ModuleId=%~1"
IF NOT DEFINED Input_ModuleId (
    CALL FnEtcLogError %~n0 "Missing required argument ^<ModuleId^>"
    EXIT /B 1
)

SET "Local_ModuleId="

:: CACHE
CALL FnEtcCacheGet ModuleId "[%Input_ModuleId%]" && (
    SET "Local_ModuleId=!Output_Cache_ModuleId!"
    GOTO RESOLVED
)

:: UNKNOWN: the module list is indexed but this module is not in it.
CALL FnEtcCacheGet Modules && GOTO UNKNOWN

:: FALLBACK: no index, so read the modules (warns once and reads the CSV).
CALL FnEtcDataModules
IF ERRORLEVEL 1 EXIT /B 1
FOR %%M IN (%Output_Data_Modules%) DO (
    IF NOT DEFINED Local_ModuleId IF /I "%Input_ModuleId%"=="%%M" SET "Local_ModuleId=%%M"
)
IF NOT DEFINED Local_ModuleId GOTO UNKNOWN

:RESOLVED
CALL FnEtcLogDebug %~n0 "Resolved module (Output_Resolved_ModuleId): %Local_ModuleId%"
ENDLOCAL ^
    & SET "Output_Resolved_ModuleId=%Local_ModuleId%"
EXIT /B 0

:UNKNOWN
CALL FnEtcLogError %~n0 "Unknown module %Input_ModuleId%"
ENDLOCAL ^
    & SET "Output_Resolved_ModuleId="
EXIT /B 1
