:: FnEtcResolveProjectPath
:: -- Input:
:: --   Output_Resolved_OrgRootPath, Output_Resolved_SuiteRootPath, Output_Resolved_ProjectRootPath
:: --   Output_Resolved_ProjectServerRootPath, Output_Resolved_ProjectClientRootPath (optional, NULL or blank for the project root)
:: -- Output:
:: --   Output_Resolved_ProjectPath        organization\suite\project, normalized, no trailing slashes
:: --   Output_Resolved_ProjectServerPath  project\server root (the project path when there is none)
:: --   Output_Resolved_ProjectClientPath  project\client root (the project path when there is none)
:: -- A Fullstack project keeps its server and client in one repository: the project path is
:: -- the repository (git, Rider, NuGet), the server path is where the server framework runs
:: -- and the client path is where the Angular client runs (npm, npx, ng, WebStorm).

@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

CALL FnEtcLogDebug %~n0 "Inputting <= Output_Resolved_OrgRootPath: %Output_Resolved_OrgRootPath%"
CALL FnEtcLogDebug %~n0 "Inputting <= Output_Resolved_SuiteRootPath: %Output_Resolved_SuiteRootPath%"
CALL FnEtcLogDebug %~n0 "Inputting <= Output_Resolved_ProjectRootPath: %Output_Resolved_ProjectRootPath%"
CALL FnEtcLogDebug %~n0 "Inputting <= Output_Resolved_ProjectServerRootPath: %Output_Resolved_ProjectServerRootPath%"
CALL FnEtcLogDebug %~n0 "Inputting <= Output_Resolved_ProjectClientRootPath: %Output_Resolved_ProjectClientRootPath%"

SET "Local_OrgPath=%Output_Resolved_OrgRootPath%"
IF NOT DEFINED Local_OrgPath (
    CALL FnEtcLogError %~n0 "Organization root path is required."
    EXIT /B 1
)
SET "Local_SuitePath=%Output_Resolved_SuiteRootPath%"
IF NOT DEFINED Local_SuitePath (
    CALL FnEtcLogError %~n0 "Suite root path is required."
    EXIT /B 1
)
SET "Local_ProjPath=%Output_Resolved_ProjectRootPath%"
IF NOT DEFINED Local_ProjPath (
    CALL FnEtcLogError %~n0 "Project root path is required."
    EXIT /B 1
)
SET "Local_ServerPath=%Output_Resolved_ProjectServerRootPath%"
IF /I "!Local_ServerPath!"=="NULL" SET "Local_ServerPath="
SET "Local_ClientPath=%Output_Resolved_ProjectClientRootPath%"
IF /I "!Local_ClientPath!"=="NULL" SET "Local_ClientPath="

:: Normalize forward slashes to backslashes
SET "Local_OrgPath=!Local_OrgPath:/=\!"
SET "Local_SuitePath=!Local_SuitePath:/=\!"
SET "Local_ProjPath=!Local_ProjPath:/=\!"
IF DEFINED Local_ServerPath SET "Local_ServerPath=!Local_ServerPath:/=\!"
IF DEFINED Local_ClientPath SET "Local_ClientPath=!Local_ClientPath:/=\!"

:: Remove a trailing backslash only if one exists
IF "!Local_OrgPath:~-1!"=="\" SET "Local_OrgPath=!Local_OrgPath:~0,-1!"
IF "!Local_SuitePath:~-1!"=="\" SET "Local_SuitePath=!Local_SuitePath:~0,-1!"
IF "!Local_ProjPath:~-1!"=="\" SET "Local_ProjPath=!Local_ProjPath:~0,-1!"
IF DEFINED Local_ServerPath IF "!Local_ServerPath:~-1!"=="\" SET "Local_ServerPath=!Local_ServerPath:~0,-1!"
IF DEFINED Local_ClientPath IF "!Local_ClientPath:~-1!"=="\" SET "Local_ClientPath=!Local_ClientPath:~0,-1!"

SET "Local_FullPath=!Local_OrgPath!\!Local_SuitePath!\!Local_ProjPath!"
SET "Local_FullServerPath=!Local_FullPath!"
SET "Local_FullClientPath=!Local_FullPath!"
IF DEFINED Local_ServerPath SET "Local_FullServerPath=!Local_FullPath!\!Local_ServerPath!"
IF DEFINED Local_ClientPath SET "Local_FullClientPath=!Local_FullPath!\!Local_ClientPath!"

ENDLOCAL ^
    & SET "Output_Resolved_ProjectPath=%Local_FullPath%" ^
    & SET "Output_Resolved_ProjectServerPath=%Local_FullServerPath%" ^
    & SET "Output_Resolved_ProjectClientPath=%Local_FullClientPath%"

IF NOT EXIST "%Output_Resolved_ProjectPath%" (
    CALL FnEtcLogError %~n0 "Derived project path does not actually exist: %Output_Resolved_ProjectPath%"
    EXIT /B 1
)

CALL FnEtcLogDebug %~n0 "Outputting => Output_Resolved_ProjectPath: %Output_Resolved_ProjectPath%"
CALL FnEtcLogDebug %~n0 "Outputting => Output_Resolved_ProjectServerPath: %Output_Resolved_ProjectServerPath%"
CALL FnEtcLogDebug %~n0 "Outputting => Output_Resolved_ProjectClientPath: %Output_Resolved_ProjectClientPath%"

EXIT /B 0
