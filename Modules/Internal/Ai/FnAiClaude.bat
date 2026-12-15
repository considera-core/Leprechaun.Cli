@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

:: [Function(FnAiClaude)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Prompt, list, optional)]
:: [Param(Flags, list, optional)]
:: [Flag(--help, Show help information)]
:: [Flag(--here, Run in the current directory)]
:: [Level(Project)]

:: Opens an interactive Claude Code session in the project root, in a new tab unless --here.
:: Anything after the project is passed to claude as its first prompt (quote it when it has
:: spaces, ex: vitals ai claude api "summarize the open TODOs").

:CONSTRUCTOR
    CALL FnEtcFlags -p "%~1" "%~2" "%~3" -a %*
    SET "Input_OrgId=%~1"
    SET "Input_SuiteId=%~2"
    SET "Input_ProjectId=%~3"
    SET "Input_Prompt="
    SET "Local_Error="
    FOR %%A IN (!Output_FnEtcFlags_Args!) DO (
        IF NOT "%%~A"=="" IF /I NOT "%%~A"=="--here" IF /I NOT "%%~A"=="--help" SET "Input_Prompt=!Input_Prompt! %%~A"
    )
    IF DEFINED Input_Prompt SET "Input_Prompt=!Input_Prompt:~1!"
    IF NOT DEFINED Input_OrgId SET "Local_Error=Missing required parameter: OrgId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_SuiteId SET "Local_Error=Missing required parameter: SuiteId" & GOTO :DESTRUCTOR
    IF NOT DEFINED Input_ProjectId SET "Local_Error=Missing required parameter: ProjectId" & GOTO :DESTRUCTOR

:FUNCTION
    CALL FnEtcFlagsContains --help
    IF ERRORLEVEL 1 (
        ECHO "Usage: FnAiClaude <OrgId> <SuiteId> <ProjectId> [Prompt] [Flags]"
        ECHO "Opens Claude Code in the project root, with an optional first prompt."
        ECHO "Flags:"
        ECHO "  --here      Run in the current directory"
        ECHO "  --help      Show help information"
        VER >NUL
        GOTO :DESTRUCTOR
    )
    CALL FnEtcFlagsContains --here
    IF ERRORLEVEL 1 GOTO :HERE
    REM The tab command line is wrapped in double quotes, so the prompt travels in single quotes.
    SET "Local_TabPrompt="
    IF DEFINED Input_Prompt SET "Local_TabPrompt='!Input_Prompt:'=''!'"
    CALL FnEtcRunInNewTab "FnAiClaude %Input_OrgId% %Input_SuiteId% %Input_ProjectId% !Local_TabPrompt! --here"
    GOTO :DESTRUCTOR

:HERE
    WHERE /Q claude
    IF ERRORLEVEL 1 SET "Local_Error=claude is not on PATH. Install Claude Code first" & GOTO :DESTRUCTOR
    CALL FnEtcResolveOrganization "%Input_OrgId%"
    CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
    CALL FnEtcResolveProject "%Input_OrgId%" "%Input_SuiteId%" "%Input_ProjectId%"
    CALL FnEtcResolveProjectPath
    IF ERRORLEVEL 1 SET "Local_Error=Failed to resolve project path" & GOTO :DESTRUCTOR
    CALL FnEtcLogInfo %~n0 "Opening Claude Code in %Input_SuiteId%/%Input_ProjectId%"
    PUSHD "!Output_Resolved_ProjectPath!"
    IF DEFINED Input_Prompt (
        CALL claude "!Input_Prompt!"
    ) ELSE (
        CALL claude
    )
    POPD

:DESTRUCTOR
    IF DEFINED Local_Error CALL FnEtcLogError %~n0 "%Local_Error%"
    SET "Input_OrgId="
    SET "Input_SuiteId="
    SET "Input_ProjectId="
    SET "Input_Prompt="
    SET "Local_Error="
    EXIT /B %ERRORLEVEL%
