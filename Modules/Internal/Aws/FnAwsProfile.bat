@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnAwsProfile)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--here, Run in the current directory)]
:: [Flag(--prod, Use the production AWS profile (appends _prod to name))]
:: [Level(Project)]

:: Sets AWS_PROFILE to the project's AwsProfile column in Projects.csv, or to the project
:: identifier when that is NULL or blank (ex: consideraweb aws profile aws)

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" "%~3" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Local_Error="
    SET "Local_Profile="
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required parameter: ProjectId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnAwsProfile <OrgId> <SuiteId> <ProjectId> [Flags]"
        ECHO "Sets AWS_PROFILE to the project's AwsProfile in Projects.csv (the project identifier when NULL or blank)."
        ECHO "Flags:"
        ECHO "  --here      Run in the current directory"
        ECHO "  --prod      Use the production AWS profile (appends _prod to name)"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcFlagsContains --here
    IF ERRORLEVEL 1 (
        CALL FnEtcResolveOrganization "%Input_OrgId%"
        CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
        CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
        IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve project %Input_SuiteId%/%Input_ProjectId%" & GOTO :DESTRUCTOR

        SET "Local_Profile=!Output_Resolved_ProjectAwsProfile!"
        IF DEFINED Local_Profile SET "Local_Profile=!Local_Profile: =!"
        IF /I "!Local_Profile!"=="NULL" SET "Local_Profile="
        IF NOT DEFINED Local_Profile SET "Local_Profile=%Input_ProjectId%"

        CALL FnEtcFlagsContains --prod
        IF ERRORLEVEL 1 SET "Local_Profile=!Local_Profile!_prod"
        SETX AWS_PROFILE "!Local_Profile!" >NUL
        SET "AWS_PROFILE=!Local_Profile!"
        CALL FnEtcLogInfo %~n0 "AWS_PROFILE set to !Local_Profile!"
        CALL FnEtcLogInfo %~n0 "Updated for future sessions. Open a new terminal, or run refreshenv, to pick it up"
    ) ELSE (
        CALL FnEtcRunInNewTab "FnAwsProfile %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Output_FnEtcFlags_Args! --here"
    )

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Local_Profile="
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
