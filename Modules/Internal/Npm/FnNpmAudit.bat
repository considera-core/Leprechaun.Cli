:: FnNpmAudit

@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnNpmAudit)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--fix, Safe automatic fix)]
:: [Flag(--away, Run in a new tab)]
:: [Level(Project)]

:CONSTRUCTOR
    CALL FnEtcFlags -p %~1 %~2 %~3 -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Local_Error="
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required argument <OrgId>" & GOTO DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required argument <SuiteId>" & GOTO DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required argument <ProjectId>" & GOTO DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --away
    IF ERRORLEVEL 1 (
        CALL FnEtcRunInNewTab "FnNpmAudit %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Output_FnEtcFlags_Args!"
    ) ELSE (
        CALL FnEtcResolveOrganization "%Input_OrgId%"
        CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
        CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
        CALL FnEtcResolveProjectPath
        IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve project path" & GOTO DESTRUCTOR
        CALL FnEtcFlagsContains --fix
        IF ERRORLEVEL 1 (
            PUSHD "!Output_Resolved_ProjectClientPath!"
            CALL npm run root-audit-fix || CALL npm audit fix
            POPD
        ) ELSE (
            PUSHD "!Output_Resolved_ProjectClientPath!"
            CALL npm run root-audit || CALL npm audit
            POPD
        )
    )

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Input_ProjectPath="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%