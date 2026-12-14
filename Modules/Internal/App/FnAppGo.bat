@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnAppGo)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--away, Run in a new tab)]
:: [Level(Suite)]

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" "%~3" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Local_Error="
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required parameter: ProjectId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnAppGo <OrgId> <SuiteId> <ProjectId> [Flags]"
        ECHO "Flags:"
        ECHO "  --away      Run in a new tab"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcFlagsContains --away
    IF ERRORLEVEL 1 (
        CALL FnEtcRunInNewTab "FnAppGo %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Output_FnEtcFlags_Args!"
    ) ELSE (
        CALL FnEtcResolveOrganization "%Input_OrgId%"
        CALL FnEtcResolveSuite "%Input_SuiteId%"
        CALL FnEtcResolveProject "%Input_ProjectId%"

        ECHO TODO: Open local launch path (client project defs only)
    )


:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Local_Profile="
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
