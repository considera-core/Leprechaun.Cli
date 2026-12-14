:: FnEtcExecFramework [server | client]
:: -- Runs the resolved project (FnEtcResolveProject must have run) by its framework.
:: -- The Angular client runs in the client path with the project's NgLaunchScript
:: -- (root-run when NULL). Every other framework runs in the server path.
:: -- A Fullstack project runs its server framework by default, and its Angular client when
:: -- called with "client". See FnEtcResolveProjectPath for the paths.
:: -- Before a server framework runs, the project's .env is loaded into this process (see
:: -- FnEtcEnvLoadDotEnv). Pass --no-env to skip it. The Angular client loads its own.

@ECHO OFF
SETLOCAL EnableExtensions DisableDelayedExpansion

SET "Input_Part=%~1"
SET "Input_Error="
SET "Local_Code=0"

CALL FnEtcResolveProjectPath
IF ERRORLEVEL 1 SET "Input_Error=Failed to resolve the project path" & GOTO Failure

SET "Input_FrameworkId=%Output_Resolved_ProjectFrameworkId%"
IF /I "%Input_Part%"=="client" SET "Input_FrameworkId=ng"
SET "Local_Path=%Output_Resolved_ProjectServerPath%"
IF /I "%Input_FrameworkId%"=="ng" SET "Local_Path=%Output_Resolved_ProjectClientPath%"
IF NOT EXIST "%Local_Path%" SET "Input_Error=Path does not exist: %Local_Path%" & GOTO Failure

IF /I "%Input_FrameworkId%"=="ng" GOTO Run
CALL FnEtcFlagsContains --no-env
IF ERRORLEVEL 1 GOTO Run
CALL FnEtcEnvLoadDotEnv
IF ERRORLEVEL 1 SET "Input_Error=Failed to load the .env of the project" & GOTO Failure

:Run

IF /I "%Input_FrameworkId%"=="dotnet" (
    PUSHD "%Local_Path%"
    CALL dotnet watch
    IF ERRORLEVEL 1 SET "Local_Code=1"
    POPD
    GOTO Done
)
IF /I "%Input_FrameworkId%"=="ng" (
    SET "Local_Script=%Output_Resolved_ProjectNgLaunchScript%"
    GOTO Ng
)
IF /I "%Input_FrameworkId%"=="caddy" (
    PUSHD "%Local_Path%"
    CALL caddy run Caddyfile
    IF ERRORLEVEL 1 SET "Local_Code=1"
    POPD
    GOTO Done
)
IF /I "%Input_FrameworkId%"=="terraform" (
    PUSHD "%Local_Path%"
    CALL terraform apply
    IF ERRORLEVEL 1 SET "Local_Code=1"
    POPD
    GOTO Done
)
IF /I "%Input_FrameworkId%"=="unity" (
    PUSHD "%Local_Path%"
    CALL Unity.exe -projectPath "%Local_Path%" -executeMethod BuildScript.Build
    IF ERRORLEVEL 1 SET "Local_Code=1"
    POPD
    GOTO Done
)
SET "Input_Error=Unsupported framework %Input_FrameworkId%"
GOTO Failure

:Ng
    IF /I "%Local_Script%"=="NULL" SET "Local_Script="
    IF NOT DEFINED Local_Script SET "Local_Script=root-run"
    PUSHD "%Local_Path%"
    CALL npm run %Local_Script%
    IF ERRORLEVEL 1 SET "Local_Code=1"
    POPD
    GOTO Done

:Done
    IF "%Local_Code%"=="1" SET "Input_Error=%Input_FrameworkId% exited with an error in %Local_Path%" & GOTO Failure
    EXIT /B 0

:Failure
    CALL FnEtcLogError FnEtcExecFramework "%Input_Error%"
    EXIT /B 1
