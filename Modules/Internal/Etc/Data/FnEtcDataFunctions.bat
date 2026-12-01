:: FnEtcDataFunctions [--index]
:: -- Reads the functions from the cache index. When the index is missing, warns and reads
:: -- Functions.csv instead. With --index, reads Functions.csv and writes every value into
:: -- the cache index (see Leprechaun-Index).
:: -- Cache keys:
:: --   Functions, FunctionsCount, Function{Module,Action,Level,Description}[<Name>],
:: --   FunctionName[<Module>][<Action>]   (lookup used by FnEtcResolveFunction)

@ECHO OFF

:: [Function(FnEtcDataFunctions)]
:: [Param(--index, switch, optional)]
:: [Return(Output_Data_Functions)]
:: [Return(Output_Data_FunctionsCount)]
:: [Return(Output_Data_Function<Index>Name)]
:: [Return(Output_Data_Function<Index>Module)]
:: [Return(Output_Data_Function<Index>Action)]
:: [Return(Output_Data_Function<Index>Level)]
:: [Return(Output_Data_Function<Index>Description)]
:: [Level(Root)]

:CONSTRUCTOR
    SET "Local_FunctionsIndexMode="
    IF /I "%~1"=="--index" SET "Local_FunctionsIndexMode=1"

    :: Clean
    CALL FnEtcLogDebug %~n0 "Clearing stale environment"
    FOR /F "delims==" %%V IN ('SET Output_Data_Function 2^>NUL') DO SET "%%V="
    SET "Local_Index=0"
    CALL FnEtcLogDebug %~n0 "Cleared stale environment"

    IF DEFINED Local_FunctionsIndexMode GOTO CSV

:CACHE
    CALL FnEtcCacheGet Functions || (CALL FnEtcCacheMiss %~n0 "Functions.csv" & GOTO CSV)
    CALL FnEtcLogDebug %~n0 "Mapping cache index to environment"
    SET "Output_Data_Functions=%Output_Cache_Functions%"
    FOR %%a IN (%Output_Data_Functions%) DO CALL :FROMCACHE %%a
    CALL FnEtcLogDebug %~n0 "Mapped %Local_Index% entries"
    GOTO FINALIZE

:FROMCACHE <Name>
    SET "Output_Data_Function%Local_Index%Name=%1"
    SET "Local_FunctionName=%1"
    FOR %%F IN (Module Action Level Description) DO CALL :FIELD %%F
    SET "Local_FunctionName="
    SET /A Local_Index+=1
    EXIT /B 0

:: Kept out of the FOR body above: a caller's FOR variable named O would otherwise be
:: substituted into %Output_Cache_...% here.
:FIELD <Field>
    CALL FnEtcCacheGet Function%1 "[%Local_FunctionName%]"
    CALL SET "Output_Data_Function%Local_Index%%1=%%Output_Cache_Function%1%%"
    EXIT /B 0

:CSV
    :: Path
    CALL FnEtcLogDebug %~n0 "Getting CSV path"
    CALL FnEtcEnvGetDataPath
    SET "Local_CsvPath=%Output_Env_DataPath%\Functions.csv"
    IF NOT EXIST "%Local_CsvPath%" SET "Input_Error=Functions.csv not found at %Local_CsvPath%" & GOTO DESTRUCTOR
    CALL FnEtcLogDebug %~n0 "Verified CSV path: %Local_CsvPath%"

    :: Map
    CALL FnEtcLogDebug %~n0 "Mapping CSV data to enviornment"
    FOR /F "usebackq skip=1 tokens=1,2,3,4,5 delims=, eol=#" %%a IN ("%Local_CsvPath%") DO (
        CALL SET "Output_Data_Functions=%%Output_Data_Functions%% %%a"
        CALL SET "Output_Data_Function%%Local_Index%%Name=%%a"
        CALL SET "Output_Data_Function%%Local_Index%%Module=%%b"
        CALL SET "Output_Data_Function%%Local_Index%%Action=%%c"
        CALL SET "Output_Data_Function%%Local_Index%%Level=%%d"
        CALL SET "Output_Data_Function%%Local_Index%%Description=%%e"
        SET /A Local_Index+=1
        IF DEFINED Local_FunctionsIndexMode (
            CALL FnEtcCacheSet "FunctionModule[%%a]" "%%b"
            CALL FnEtcCacheSet "FunctionAction[%%a]" "%%c"
            CALL FnEtcCacheSet "FunctionLevel[%%a]" "%%d"
            CALL FnEtcCacheSet "FunctionDescription[%%a]" "%%e"
            CALL FnEtcCacheSet "FunctionName[%%b][%%c]" "%%a"
        )
    )
    CALL FnEtcLogDebug %~n0 "Mapped %Local_Index% entries"

    :: Trim leading separator
    IF DEFINED Output_Data_Functions SET "Output_Data_Functions=%Output_Data_Functions:~1%"

    IF DEFINED Local_FunctionsIndexMode (
        CALL FnEtcCacheSet "Functions" "%Output_Data_Functions%"
        CALL FnEtcCacheSet "FunctionsCount" "%Local_Index%"
    )

:FINALIZE
    SET "Output_Data_FunctionsCount=%Local_Index%"
    GOTO DESTRUCTOR

:DESTRUCTOR
    SET "Local_FunctionsIndexMode="
    IF DEFINED Input_Error CALL FnEtcLogError %~n0 "%Input_Error%"
    CALL FnEtcLogDebug %~n0 "Finished"
    EXIT /B %ERRORLEVEL%
