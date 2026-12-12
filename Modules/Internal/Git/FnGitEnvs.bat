@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnGitEnvs)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--here, Run in the current directory)]
:: [Flag(--verbose, Log each step, not only errors and the summary)]
:: [Level(Project)]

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
        ECHO "Usage: FnGitEnvs <OrgId> <SuiteId> <ProjectId> [Flags]"
        ECHO "Lists the repository and environment secrets and variables of the project's GitHub repo. Secret values are never shown. Needs the gh CLI, authenticated."
        ECHO "Flags:"
        ECHO "  --here      Run in the current directory"
        ECHO "  --verbose   Log each step, not only errors and the summary"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcFlagsContains --here
    IF ERRORLEVEL 1 (
        SET "Local_Verbose="
        CALL FnEtcFlagsContains --verbose
        IF ERRORLEVEL 1 SET "Local_Verbose=1"
        CALL FnEtcResolveOrganization "%Input_OrgId%"
        CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
        CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
        CALL FnEtcResolveProjectPath
        IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve project path" & GOTO :DESTRUCTOR

        WHERE gh >NUL 2>&1
        IF ERRORLEVEL 1 SET "Local_Error=gh CLI not found on PATH. Install GitHub CLI and run gh auth login" & GOTO :DESTRUCTOR

        REM gh has no -C flag, so it resolves owner/repo from the git remote of the current directory.
        PUSHD "!Output_Resolved_ProjectPath!"
        IF DEFINED Local_Verbose CALL FnEtcLogInfo %~n0 "Resolving GitHub repo for %Input_SuiteId%/%Input_ProjectId%"
        SET "Local_Repo="
        FOR /F "delims=" %%R IN ('gh repo view --json nameWithOwner --jq ".nameWithOwner" 2^>NUL') DO SET "Local_Repo=%%R"
        IF NOT DEFINED Local_Repo SET "Local_Error=Could not resolve GitHub repo for %Input_SuiteId%/%Input_ProjectId%. Check the github.com remote and gh auth status" & POPD & GOTO :DESTRUCTOR

        IF DEFINED Local_Verbose CALL FnEtcLogInfo %~n0 "Fetching environments for !Local_Repo!"
        SET "Local_EnvCount="
        FOR /F "delims=" %%C IN ('gh api "/repos/{owner}/{repo}/environments" --jq ".total_count" 2^>NUL') DO SET "Local_EnvCount=%%C"
        IF NOT DEFINED Local_EnvCount SET "Local_Error=Failed to query environments for !Local_Repo!. The token may lack access to the repo" & POPD & GOTO :DESTRUCTOR

        CALL :PRINTSCOPE ""
        FOR /F "delims=" %%E IN ('gh api "/repos/{owner}/{repo}/environments?per_page=100" --paginate --jq ".environments[].name" 2^>NUL') DO CALL :PRINTSCOPE "%%E"
        ECHO.

        CALL FnEtcLogInfo %~n0 "!Local_EnvCount! environments in !Local_Repo!"
        POPD
    ) ELSE (
        CALL FnEtcRunInNewTab "FnGitEnvs %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Output_FnEtcFlags_Args! --here"
    )

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Local_Verbose="
    SET "Local_Repo="
    SET "Local_EnvCount="
    SET "Local_Env="
    SET "Local_EnvArg="
    SET "Local_Found="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%

:: PRINTSCOPE <Environment>
:: -- Prints the secrets (names only, values masked) and variables of one environment,
:: -- or of the repository itself when <Environment> is empty.
:PRINTSCOPE
    SET "Local_Env=%~1"
    SET "Local_EnvArg="
    IF DEFINED Local_Env SET "Local_EnvArg=--env "%~1""
    ECHO.
    IF DEFINED Local_Env (
        ECHO   Environment: !Local_Env!
    ) ELSE (
        ECHO   Repository
    )

    ECHO     Secrets:
    SET "Local_Found="
    FOR /F "delims=" %%S IN ('gh secret list !Local_EnvArg! --json name --jq ".[].name" 2^>NUL') DO (
        SET "Local_Found=1"
        ECHO       %%S = ****
    )
    IF NOT DEFINED Local_Found ECHO       (none)

    REM One tab separated row per variable: name, value. Delayed expansion is off while
    REM echoing, so ! and other specials in values print literally.
    ECHO     Variables:
    SET "Local_Found="
    FOR /F "tokens=1* delims=	" %%V IN ('gh variable list !Local_EnvArg! --json name^,value --jq ".[] | [.name, .value] | @tsv" 2^>NUL') DO (
        SET "Local_Found=1"
        SETLOCAL DisableDelayedExpansion
        ECHO       %%V = %%W
        ENDLOCAL
    )
    IF NOT DEFINED Local_Found ECHO       (none)
    EXIT /B 0
