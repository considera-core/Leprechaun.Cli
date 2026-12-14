@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnGitOpen)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--here, Run in the current directory)]
:: [Level(Project)]

:: Opens the pull request of the current branch in the browser, like Ctrl+R in GitHub Desktop.
:: The existing PR is opened when there is one. Otherwise, when the branch has commits ahead of
:: the default branch, it is pushed and a new PR is started through gh. Projects on their
:: default branch, on a detached HEAD, or with nothing ahead are skipped.

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" "%~3" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Local_Error="
    SET "Local_Branch="
    SET "Local_Base="
    SET "Local_Ahead=0"
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required parameter: ProjectId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnGitOpen <OrgId> <SuiteId> <ProjectId> [Flags]"
        ECHO "Opens the PR of the current branch in the browser, or pushes and starts one when the branch has new commits."
        ECHO "Flags:"
        ECHO "  --here      Run in the current directory"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcFlagsContains --here
    IF ERRORLEVEL 1 GOTO :HERE
    CALL FnEtcRunInNewTab "FnGitOpen %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Output_FnEtcFlags_Args! --here"
    GOTO :DESTRUCTOR

:HERE
    WHERE /Q gh
    IF ERRORLEVEL 1 SET "Local_Error=gh is not on PATH. Install the GitHub CLI and run gh auth login" & GOTO :DESTRUCTOR
    CALL FnEtcResolveOrganization "%Input_OrgId%"
    CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
    CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
    CALL FnEtcResolveProjectPath
    IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve project path" & GOTO :DESTRUCTOR
    SET "Local_Path=!Output_Resolved_ProjectPath!"

    FOR /F "delims=" %%B IN ('git -C "!Local_Path!" branch --show-current') DO SET "Local_Branch=%%B"
    IF NOT DEFINED Local_Branch (
        CALL FnEtcLogWarning %~n0 "%Input_SuiteId%/%Input_ProjectId% is on a detached HEAD, skipping"
        GOTO :DESTRUCTOR
    )

    REM The default branch is origin/HEAD, falling back to the project's home branch.
    FOR /F "delims=" %%B IN ('git -C "!Local_Path!" symbolic-ref --short refs/remotes/origin/HEAD 2^>NUL') DO SET "Local_Base=%%B"
    IF NOT DEFINED Local_Base SET "Local_Base=origin/!Output_Resolved_ProjectHomeBranch!"
    IF /I "!Local_Base!"=="origin/!Local_Branch!" (
        CALL FnEtcLogInfo %~n0 "%Input_SuiteId%/%Input_ProjectId% is on its default branch !Local_Branch!, nothing to open"
        GOTO :DESTRUCTOR
    )

    PUSHD "!Local_Path!"
    gh pr view --web >NUL 2>&1
    IF NOT ERRORLEVEL 1 (
        CALL FnEtcLogInfo %~n0 "Opened the existing PR for !Local_Branch! in %Input_SuiteId%/%Input_ProjectId%"
        POPD
        GOTO :DESTRUCTOR
    )

    FOR /F "delims=" %%C IN ('git rev-list --count !Local_Base!..HEAD 2^>NUL') DO SET "Local_Ahead=%%C"
    IF "!Local_Ahead!"=="0" (
        CALL FnEtcLogInfo %~n0 "No commits on !Local_Branch! ahead of !Local_Base! in %Input_SuiteId%/%Input_ProjectId%, skipping"
        POPD
        GOTO :DESTRUCTOR
    )

    CALL FnEtcLogInfo %~n0 "Starting a PR for !Local_Branch! in %Input_SuiteId%/%Input_ProjectId% (!Local_Ahead! commit(s) ahead of !Local_Base!)"
    git push -u origin HEAD
    IF ERRORLEVEL 1 SET "Local_Error=git push failed for %Input_SuiteId%/%Input_ProjectId%" & POPD & GOTO :DESTRUCTOR
    gh pr create --web --fill
    IF ERRORLEVEL 1 SET "Local_Error=gh pr create failed for %Input_SuiteId%/%Input_ProjectId%"
    POPD

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Local_Branch="
    SET "Local_Base="
    SET "Local_Ahead="
    SET "Local_Path="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
