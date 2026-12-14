@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnAwsOpenSearch)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(Environment, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--stop, Close the tunnel and remove its hosts entry)]
:: [Level(Suite)]

:: Opens OpenSearch Dashboards for an environment of the suite. The environments are read from
:: Data\Organizations\<Org>\<Suite>\Aws.OpenSearch.csv:
::   Environment,DashboardsUrl,DomainHost,JumpInstanceId,Region
:: A public domain has a DashboardsUrl and is opened in the browser. A VPC domain has a
:: DomainHost and a JumpInstanceId (use NULL for the DashboardsUrl), and is reached through an
:: SSM port forward on the jump host (FnAwsOpenSearchStart.ps1, which elevates to map the
:: domain to 127.0.0.1 in the hosts file). --stop (or "stop") closes the tunnel again
:: (FnAwsOpenSearchStop.ps1). AWS_PROFILE is passed on when it is set (see aws profile).
:: Suites without the CSV are skipped.

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_Environment=%~3"
    SET "Local_Error="
    SET "Local_Stop="
    SET "Local_Found="
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnAwsOpenSearch <OrgId> <SuiteId> <Environment> [stop] [Flags]"
        ECHO "Opens OpenSearch Dashboards for an environment listed in the suite's Aws.OpenSearch.csv."
        ECHO "VPC domains are reached through an SSM tunnel on the jump host, which needs the aws CLI and session-manager-plugin."
        ECHO "Flags:"
        ECHO "  --stop      Close the tunnel and remove its hosts entry"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    IF NOT DEFINED Input_Environment SET "Local_Error=Missing required parameter: Environment" & GOTO :DESTRUCTOR
    CALL FnEtcFlagsContains --stop
    IF ERRORLEVEL 1 SET "Local_Stop=1"
    IF /I "%~4"=="stop" SET "Local_Stop=1"

    CALL FnEtcResolveOrganization "%Input_OrgId%"
    IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve organization %Input_OrgId%" & GOTO :DESTRUCTOR
    CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
    IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve suite %Input_SuiteId%" & GOTO :DESTRUCTOR
    CALL FnEtcEnvGetDataPath
    IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve the Data directory" & GOTO :DESTRUCTOR
    SET "Local_DataFile=!Output_Env_DataPath!\Organizations\!Output_Resolved_OrgIdentifier!\!Output_Resolved_SuiteIdentifier!\Aws.OpenSearch.csv"
    IF NOT EXIST "!Local_DataFile!" (
        CALL FnEtcLogInfo %~n0 "No Aws.OpenSearch.csv for %Input_OrgId%/%Input_SuiteId%, skipping"
        GOTO :DESTRUCTOR
    )

    REM MAPPING(A: Environment, B: DashboardsUrl, C: DomainHost, D: JumpInstanceId, E: Region). Every column needs a value (NULL when unused).
    FOR /F "usebackq skip=1 tokens=1-5 delims=, eol=#" %%a IN ("!Local_DataFile!") DO (
        IF /I "%%a"=="%Input_Environment%" (
            SET "Local_Found=1"
            SET "Local_Url=%%b"
            SET "Local_Host=%%c"
            SET "Local_Instance=%%d"
            SET "Local_Region=%%e"
        )
    )
    IF NOT DEFINED Local_Found SET "Local_Error=Unknown OpenSearch environment %Input_Environment% for %Input_SuiteId%. See !Local_DataFile!" & GOTO :DESTRUCTOR
    IF /I "!Local_Url!"=="NULL" SET "Local_Url="
    IF /I "!Local_Host!"=="NULL" SET "Local_Host="
    IF /I "!Local_Instance!"=="NULL" SET "Local_Instance="
    IF /I "!Local_Region!"=="NULL" SET "Local_Region="
    IF NOT DEFINED Local_Region SET "Local_Region=us-east-1"

    IF DEFINED Local_Url (
        IF DEFINED Local_Stop (
            CALL FnEtcLogInfo %~n0 "%Input_Environment% is a public domain without a tunnel, nothing to stop"
            GOTO :DESTRUCTOR
        )
        CALL FnEtcLogInfo %~n0 "Opening OpenSearch Dashboards for %Input_SuiteId% %Input_Environment%"
        START "" "!Local_Url!"
        GOTO :DESTRUCTOR
    )
    IF NOT DEFINED Local_Host SET "Local_Error=%Input_Environment% has neither a DashboardsUrl nor a DomainHost in !Local_DataFile!" & GOTO :DESTRUCTOR

    IF DEFINED Local_Stop (
        CALL FnEtcLogInfo %~n0 "Closing the OpenSearch tunnel for %Input_SuiteId% %Input_Environment%"
        powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0FnAwsOpenSearchStop.ps1" -OpenSearchHost "!Local_Host!"
        IF ERRORLEVEL 1 SET "Local_Error=Failed to close the OpenSearch tunnel for %Input_Environment%"
        GOTO :DESTRUCTOR
    )

    IF NOT DEFINED Local_Instance SET "Local_Error=%Input_Environment% has a DomainHost but no JumpInstanceId in !Local_DataFile!" & GOTO :DESTRUCTOR
    SET "Local_ProfileArg="
    IF DEFINED AWS_PROFILE SET "Local_ProfileArg=-Profile !AWS_PROFILE!"
    CALL FnEtcLogInfo %~n0 "Opening an OpenSearch tunnel for %Input_SuiteId% %Input_Environment%. This elevates to edit the hosts file, keep the tunnel window open while using Dashboards"
    CALL FnEtcLogInfo %~n0 "When finished run: %Input_SuiteId% aws opensearch %Input_Environment% --stop"
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0FnAwsOpenSearchStart.ps1" -InstanceId "!Local_Instance!" -OpenSearchHost "!Local_Host!" -Region "!Local_Region!" !Local_ProfileArg!
    IF ERRORLEVEL 1 SET "Local_Error=Failed to open the OpenSearch tunnel for %Input_Environment%"

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_Environment="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
