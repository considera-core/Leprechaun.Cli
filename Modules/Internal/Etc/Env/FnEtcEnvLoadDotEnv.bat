:: FnEtcEnvLoadDotEnv
:: -- Loads a .env file of the resolved project into the caller's environment (no SETLOCAL,
:: -- on purpose). Call it after FnEtcResolveProjectPath, with delayed expansion OFF, so a
:: -- "!" in a value is kept.
:: -- The file is ProjectDotEnvPath when the project sets one (relative to the project root,
:: -- or absolute). Otherwise the first .env found in, in order: the server path, the project
:: -- root, the folders one level below the project root, then two levels below. node_modules,
:: -- bin, obj and dot folders are not searched.
:: -- Lines are KEY=VALUE. Blank lines and # comments are skipped, and one pair of
:: -- surrounding double or single quotes is removed from a value.
:: -- Input:
:: --   Output_Resolved_ProjectPath, Output_Resolved_ProjectServerPath, Output_Resolved_ProjectDotEnvPath
:: -- Output:
:: --   Output_Env_DotEnvFile      the file that was loaded, blank when none was found
:: --   Output_Env_DotEnvCount     number of variables set
:: -- Returns 1 only when ProjectDotEnvPath is set and the file does not exist.

@ECHO OFF

SET "Output_Env_DotEnvFile="
SET "Output_Env_DotEnvCount=0"
SET "Local_DotEnvPath=%Output_Resolved_ProjectDotEnvPath%"
IF /I "%Local_DotEnvPath%"=="NULL" SET "Local_DotEnvPath="

IF NOT DEFINED Local_DotEnvPath GOTO :Search
SET "Local_DotEnvPath=%Local_DotEnvPath:/=\%"
SET "Local_DotEnvAbsolute="
IF "%Local_DotEnvPath:~1,1%"==":" SET "Local_DotEnvAbsolute=1"
IF "%Local_DotEnvPath:~0,2%"=="\\" SET "Local_DotEnvAbsolute=1"
IF NOT DEFINED Local_DotEnvAbsolute SET "Local_DotEnvPath=%Output_Resolved_ProjectPath%\%Local_DotEnvPath%"
SET "Local_DotEnvAbsolute="
IF NOT EXIST "%Local_DotEnvPath%" (
    CALL FnEtcLogWarning FnEtcEnvLoadDotEnv "ProjectDotEnvPath does not exist: %Local_DotEnvPath%"
    SET "Local_DotEnvPath="
    EXIT /B 1
)
SET "Output_Env_DotEnvFile=%Local_DotEnvPath%"
SET "Local_DotEnvPath="
GOTO :Load

:Search
    IF EXIST "%Output_Resolved_ProjectServerPath%\.env" SET "Output_Env_DotEnvFile=%Output_Resolved_ProjectServerPath%\.env" & GOTO :Load
    IF EXIST "%Output_Resolved_ProjectPath%\.env" SET "Output_Env_DotEnvFile=%Output_Resolved_ProjectPath%\.env" & GOTO :Load
    FOR /D %%A IN ("%Output_Resolved_ProjectPath%\*") DO IF NOT DEFINED Output_Env_DotEnvFile CALL :Probe "%%~fA"
    IF DEFINED Output_Env_DotEnvFile GOTO :Load
    FOR /D %%A IN ("%Output_Resolved_ProjectPath%\*") DO IF NOT DEFINED Output_Env_DotEnvFile CALL :Descend "%%~fA"
    IF DEFINED Output_Env_DotEnvFile GOTO :Load
    CALL FnEtcLogDebug FnEtcEnvLoadDotEnv "No .env found within two levels of %Output_Resolved_ProjectPath%"
    EXIT /B 0

:: Descend <Folder> -- probes the folders directly inside <Folder>.
:Descend
    CALL :Skippable "%~nx1" && EXIT /B 0
    FOR /D %%B IN ("%~1\*") DO IF NOT DEFINED Output_Env_DotEnvFile CALL :Probe "%%~fB"
    EXIT /B 0

:: Probe <Folder> -- takes <Folder>\.env when the folder may be searched.
:Probe
    CALL :Skippable "%~nx1" && EXIT /B 0
    IF EXIST "%~1\.env" SET "Output_Env_DotEnvFile=%~1\.env"
    EXIT /B 0

:: Skippable <Name> -- returns 0 for folders that are never searched.
:Skippable
    IF /I "%~1"=="node_modules" EXIT /B 0
    IF /I "%~1"=="bin" EXIT /B 0
    IF /I "%~1"=="obj" EXIT /B 0
    SET "Local_DotEnvName=%~1"
    IF "%Local_DotEnvName:~0,1%"=="." SET "Local_DotEnvName=" & EXIT /B 0
    SET "Local_DotEnvName="
    EXIT /B 1

:Load
    FOR /F "usebackq eol=# tokens=1* delims==" %%K IN ("%Output_Env_DotEnvFile%") DO (
        SET "Local_DotEnvKey=%%K"
        SET "Local_DotEnvValue=%%L"
        CALL :Assign
    )
    SET "Local_DotEnvKey="
    SET "Local_DotEnvValue="
    CALL FnEtcLogInfo FnEtcEnvLoadDotEnv "Loaded %Output_Env_DotEnvCount% variable(s) from %Output_Env_DotEnvFile%"
    EXIT /B 0

:: Assign -- sets Local_DotEnvKey to Local_DotEnvValue. The value leaves the delayed
:: expansion scope through a FOR variable, so &, |, < and ! in it survive.
:Assign
    IF NOT DEFINED Local_DotEnvKey EXIT /B 0
    SET "Local_DotEnvKey=%Local_DotEnvKey: =%"
    IF NOT DEFINED Local_DotEnvKey EXIT /B 0
    SET /A Output_Env_DotEnvCount+=1
    SET "%Local_DotEnvKey%="
    IF NOT DEFINED Local_DotEnvValue EXIT /B 0
    SETLOCAL EnableDelayedExpansion
    SET "Local_V=!Local_DotEnvValue!"
    SET "Local_Q=!Local_V:~0,1!!Local_V:~-1!"
    SET Local_Q=!Local_Q:"=D!
    SET "Local_Q=!Local_Q:'=S!"
    IF NOT "!Local_V:~1!"=="" (
        IF "!Local_Q!"=="DD" SET "Local_V=!Local_V:~1,-1!"
        IF "!Local_Q!"=="SS" SET "Local_V=!Local_V:~1,-1!"
    )
    IF NOT DEFINED Local_V ENDLOCAL & EXIT /B 0
    FOR /F delims^=^ eol^= %%V IN ("!Local_V!") DO ENDLOCAL & SET "%Local_DotEnvKey%=%%V"
    EXIT /B 0
