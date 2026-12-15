@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnGitPush)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--here, Run in the current directory)]
:: [Level(Project)]

:: Pushes the current branch. A branch without an upstream is pushed to origin and tracked.

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" "%~3" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Local_Error="
    SET "Local_Branch="
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required parameter: ProjectId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnGitPush <OrgId> <SuiteId> <ProjectId> [Flags]"
        ECHO "Pushes the current branch, setting origin as its upstream when it has none."
        ECHO "Flags:"
        ECHO "  --here      Run in the current directory"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcFlagsContains --here
    IF ERRORLEVEL 1 GOTO :HERE
    CALL FnEtcRunInNewTab "FnGitPush %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Output_FnEtcFlags_Args! --here"
    GOTO :DESTRUCTOR

:HERE
    CALL FnEtcResolveOrganization "%Input_OrgId%"
    CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
    CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
    CALL FnEtcResolveProjectPath
    IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve project path" & GOTO :DESTRUCTOR
    FOR /F "delims=" %%B IN ('git -C "!Output_Resolved_ProjectPath!" branch --show-current') DO SET "Local_Branch=%%B"
    IF NOT DEFINED Local_Branch (
        CALL FnEtcLogWarning %~n0 "%Input_SuiteId%/%Input_ProjectId% is on a detached HEAD, skipping"
        GOTO :DESTRUCTOR
    )
    git -C "!Output_Resolved_ProjectPath!" rev-parse --abbrev-ref --symbolic-full-name "@{u}" >NUL 2>&1
    IF ERRORLEVEL 1 (
        CALL FnEtcLogInfo %~n0 "Pushing !Local_Branch! of %Input_SuiteId%/%Input_ProjectId% to origin and tracking it"
        git -C "!Output_Resolved_ProjectPath!" push -u origin HEAD
    ) ELSE (
        CALL FnEtcLogInfo %~n0 "Pushing !Local_Branch! of %Input_SuiteId%/%Input_ProjectId%"
        git -C "!Output_Resolved_ProjectPath!" push
    )
    IF ERRORLEVEL 1 SET "Local_Error=git push failed for %Input_SuiteId%/%Input_ProjectId%"

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Local_Branch="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
