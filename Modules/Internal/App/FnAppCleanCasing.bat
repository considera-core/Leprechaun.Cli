@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnAppCleanCasing)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--here, Run in the current directory)]
:: [Flag(--fix, Lowercase the safe words in place)]
:: [Level(Project)]

:: Scans the Angular i18n template text of the client for improper Title Casing (the policy is
:: sentence case: only the first word of a phrase is capitalized, "Review order" not
:: "Review Order") and writes a report to <drive>\.tmp\casing\<SuiteId>-<ProjectId>.txt.
:: --fix conservatively lowercases the safe words in place (FnAppCleanCasing.ps1).
:: Projects that are not Angular (ng framework or Fullstack) are skipped.

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" "%~3" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Local_Error="
    SET "Local_OutputPath=%~d0\.tmp\casing"
    SET "Local_FixSwitch="
    SET "Local_IsAngular="
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required parameter: ProjectId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnAppCleanCasing <OrgId> <SuiteId> <ProjectId> [Flags]"
        ECHO "Scans the Angular client for improper Title Casing and saves the report to <drive>\.tmp\casing."
        ECHO "Flags:"
        ECHO "  --fix       Lowercase the safe words in place"
        ECHO "  --here      Run in the current directory"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcFlagsContains --here
    IF ERRORLEVEL 1 GOTO :HERE
    CALL FnEtcRunInNewTab "FnAppCleanCasing %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Output_FnEtcFlags_Args! --here"
    GOTO :DESTRUCTOR

:HERE
    CALL FnEtcResolveOrganization "%Input_OrgId%"
    CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
    CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
    CALL FnEtcResolveProjectPath
    IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve project path" & GOTO :DESTRUCTOR
    IF /I "!Output_Resolved_ProjectFrameworkId!"=="ng" SET "Local_IsAngular=1"
    IF /I "!Output_Resolved_ProjectType!"=="Fullstack" SET "Local_IsAngular=1"
    IF NOT DEFINED Local_IsAngular (
        CALL FnEtcLogInfo %~n0 "%Input_SuiteId%/%Input_ProjectId% is not an Angular project, skipping"
        GOTO :DESTRUCTOR
    )
    IF NOT EXIST "!Output_Resolved_ProjectClientPath!" SET "Local_Error=Client path does not exist: !Output_Resolved_ProjectClientPath!" & GOTO :DESTRUCTOR
    IF NOT EXIST "!Local_OutputPath!" MKDIR "!Local_OutputPath!"
    IF NOT EXIST "!Local_OutputPath!" SET "Local_Error=Could not create output directory !Local_OutputPath!" & GOTO :DESTRUCTOR
    SET "Local_ReportPath=!Local_OutputPath!\%Input_SuiteId%-%Input_ProjectId%.txt"
    CALL FnEtcFlagsContains --fix
    IF ERRORLEVEL 1 SET "Local_FixSwitch=-Fix"

    CALL FnEtcLogInfo %~n0 "Scanning %Input_SuiteId%/%Input_ProjectId% for improper Title Casing"
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0FnAppCleanCasing.ps1" -ClientPath "!Output_Resolved_ProjectClientPath!" -ReportPath "!Local_ReportPath!" !Local_FixSwitch!
    SET "Local_Code=!ERRORLEVEL!"
    IF "!Local_Code!"=="0" (
        CALL FnEtcLogInfo %~n0 "No improper Title Casing found in %Input_SuiteId%/%Input_ProjectId%"
    ) ELSE IF "!Local_Code!"=="2" (
        CALL FnEtcLogWarning %~n0 "Improper Title Casing found in %Input_SuiteId%/%Input_ProjectId%, see !Local_ReportPath!"
    ) ELSE (
        SET "Local_Error=Casing scan failed for %Input_SuiteId%/%Input_ProjectId%"
    )

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Local_OutputPath="
    SET "Local_ReportPath="
    SET "Local_FixSwitch="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
