@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnAppValidate)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Level(Project)]

:: Checks that the project is on disk: its root, and its server and client roots when they are
:: set (Fullstack). Runs in this window, so a suite or organization wide call prints one line
:: per project.

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" "%~3" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Local_Error="
    SET "Local_Missing="
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required parameter: ProjectId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnAppValidate <OrgId> <SuiteId> <ProjectId> [Flags]"
        ECHO "Checks the project root, and its server and client roots when set, exist on disk."
        ECHO "Flags:"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcResolveOrganization "%Input_OrgId%"
    IF ERRORLEVEL 1 SET "Local_Error=Unknown organization %Input_OrgId%" & GOTO :DESTRUCTOR
    CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
    IF ERRORLEVEL 1 SET "Local_Error=Unknown suite %Input_OrgId%/%Input_SuiteId%" & GOTO :DESTRUCTOR
    CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
    IF ERRORLEVEL 1 SET "Local_Error=Unknown project %Input_SuiteId%/%Input_ProjectId%" & GOTO :DESTRUCTOR
    REM FnEtcResolveProjectPath logs and fails when the project root is missing, the other paths are checked here.
    CALL FnEtcResolveProjectPath
    IF ERRORLEVEL 1 SET "Local_Error=Missing project %Input_SuiteId%/%Input_ProjectId%" & GOTO :DESTRUCTOR
    IF NOT EXIST "!Output_Resolved_ProjectServerPath!" SET "Local_Missing=!Local_Missing! server:!Output_Resolved_ProjectServerPath!"
    IF NOT EXIST "!Output_Resolved_ProjectClientPath!" SET "Local_Missing=!Local_Missing! client:!Output_Resolved_ProjectClientPath!"
    IF DEFINED Local_Missing SET "Local_Error=%Input_SuiteId%/%Input_ProjectId% is missing!Local_Missing!" & GOTO :DESTRUCTOR
    CALL FnEtcLogInfo %~n0 "Found %Input_SuiteId%/%Input_ProjectId% at !Output_Resolved_ProjectPath!"

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Local_Missing="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
