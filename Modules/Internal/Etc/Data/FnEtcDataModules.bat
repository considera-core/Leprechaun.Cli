:: FnEtcDataModules [--index]
:: -- Reads the modules from the cache index. When the index is missing, warns and reads
:: -- Modules.csv instead. With --index, reads Modules.csv and writes every value into the
:: -- cache index (see Leprechaun-Index).
:: -- Output:
:: --   Output_Data_Modules                     (ModuleIdentifier[]) space separated module identifiers
:: --   Output_Data_ModulesCount                (Computed) number of modules
:: --   Output_Data_Module<Index>Id             (ModuleIdentifier) module identifier
:: -- Cache keys:
:: --   Modules, ModulesCount, ModuleId[<ModuleId>]

@ECHO OFF

SET "Local_ModulesIndexMode="
IF /I "%~1"=="--index" SET "Local_ModulesIndexMode=1"

:: Clear existing
CALL FnEtcLogDebug %~n0 "Clearing existing data..."
FOR /F "delims==" %%V IN ('SET Output_Data_Module 2^>NUL') DO SET "%%V="
SET "Local_Index=0"
CALL FnEtcLogDebug %~n0 "Cleared existing data."

IF DEFINED Local_ModulesIndexMode GOTO CSV

:: CACHE
CALL FnEtcCacheGet Modules || (CALL FnEtcCacheMiss %~n0 "Modules.csv" & GOTO CSV)
SET "Output_Data_Modules=%Output_Cache_Modules%"
FOR %%a IN (%Output_Data_Modules%) DO CALL :FROMCACHE %%a
GOTO DONE

:FROMCACHE <ModuleId>
    SET "Output_Data_Module%Local_Index%Id=%1"
    SET /A Local_Index+=1
    EXIT /B 0

:CSV
:: Resolve source
CALL FnEtcLogDebug %~n0 "Resolving data path..."
CALL FnEtcEnvGetDataPath
CALL FnEtcLogDebug %~n0 "Resolved data path (Output_Env_DataPath): %Output_Env_DataPath%"

CALL FnEtcLogDebug %~n0 "Verifying data path..."
SET "Local_DataModulesFile=%Output_Env_DataPath%\Modules.csv"
IF NOT EXIST "%Local_DataModulesFile%" (
    CALL FnEtcLogError %~n0 "Modules.csv not found at %Local_DataModulesFile%"
    SET "Local_ModulesIndexMode="
    EXIT /B 1
)
CALL FnEtcLogDebug %~n0 "Verified data path (Local_DataModulesFile): %Local_DataModulesFile%"

:: Map to output
CALL FnEtcLogDebug %~n0 "Mapping data..."
FOR /F "usebackq skip=1 tokens=1 delims=, eol=#" %%a IN ("%Local_DataModulesFile%") DO (
    CALL SET "Output_Data_Modules=%%Output_Data_Modules%% %%a"
    CALL SET "Output_Data_Module%%Local_Index%%Id=%%a"
    SET /A Local_Index+=1
    IF DEFINED Local_ModulesIndexMode CALL FnEtcCacheSet "ModuleId[%%a]" "%%a"
    CALL FnEtcLogDebug %~n0 "Mapped (Output_Data_Module%%Local_Index%%Id): %%a"
)
CALL FnEtcLogDebug %~n0 "Mapped data."

:: Trim the leading separator so the joined form iterates cleanly.
IF DEFINED Output_Data_Modules SET "Output_Data_Modules=%Output_Data_Modules:~1%"

IF DEFINED Local_ModulesIndexMode (
    CALL FnEtcCacheSet "Modules" "%Output_Data_Modules%"
    CALL FnEtcCacheSet "ModulesCount" "%Local_Index%"
)

:DONE
SET "Output_Data_ModulesCount=%Local_Index%"
SET "Local_ModulesIndexMode="
EXIT /B 0
