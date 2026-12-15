:: leprechaun <Command> <Arg[]>
:: ^| leprechaun exec <Module> <Action> <Flag[]> -a <Arg[]> (=> FnEtcDispatch global)
:: ^| leprechaun exec <OrgId> <Module> <Action> <Flag[]> -a <Arg[]> (=> FnEtcDispatch organization)
:: ^| leprechaun exec <OrgId> <SuiteId> <Module> <Action> <Flag[]> -a <Arg[]> (=> FnEtcDispatch suite)
:: ^| leprechaun exec <OrgId> <SuiteId> <ProjectId> <Module> <Action> <Flag[]> -a <Arg[]> (=> FnEtcDispatch project)
:: ^| leprechaun function <Submodule> <Action> -a <Arg[]>
:: ^| leprechaun edit
:: ^| leprechaun build
:: ^| leprechaun index
:: ^| leprechaun clean
:: ^| leprechaun gui [<Browser>] [--bootstrap] [--no-open]
:: ^| leprechaun list ^<Orgs^|Suites^|Projects^|Modules^> [<OrgId> [<SuiteId> [<ProjectId>]]]
:: ^| leprechaun version [--offline]
:: ^| leprechaun tools ^<Powershell^|CommandPrompt^|Bash^> [--include <Tool[]>] [--exclude <Tool[]>] [--dry-run]
:: ^| leprechaun integrity [--fix] [--update]
:: ^| leprechaun instances [view ^| active ^| pick [^<N^|P^|I^>] ^| upgrade-from-base [^<N^|P^|I^>]] [--detailed] [--into <Branch>] [--root <Path>] [--offline]
:: -- Params:
:: --   Commands:
:: --   ^| exec <OrgId> <SuiteId> <Module> <Action> <Flag[]> -a <Arg[]>
:: --   ^| function <Submodule> <Action> <Flag[]> -a <Arg[]>
:: --   ^| edit
:: -- Inputs:
:: -- Outputs:
:: --   void

@ECHO OFF
SETLOCAL EnableExtensions EnableDelayedExpansion

SET "Input_Command=%~1"
SET "Local_Root=%~dp0"

:: Every argument after the command, however many there are (%2 to %9 caps at eight).
:: SHIFT moves %0 too, which is why the Dispatch folder is kept in Local_Root first.
SET "Input_Rest="
:REST
    SHIFT
    IF "%~1"=="" GOTO RESTED
    SET "Input_Rest=%Input_Rest% %1"
    GOTO REST
:RESTED

IF /I "%Input_Command%"=="edit" CALL CODE "%Local_Root%.." & EXIT /B 0
IF /I "%Input_Command%"=="build" CALL FnExternalBootstrapShortcuts & EXIT /B 0
:: !ERRORLEVEL! (delayed) carries the command's exit code out; a bare EXIT /B after CALL on one line loses it.
IF /I "%Input_Command%"=="index" CALL "%Local_Root%Leprechaun-Index.bat" & EXIT /B !ERRORLEVEL!
IF /I "%Input_Command%"=="clean" CALL "%Local_Root%Leprechaun-Clean.bat" & EXIT /B !ERRORLEVEL!
IF /I "%Input_Command%"=="gui" CALL "%Local_Root%Leprechaun-Gui.bat" %Input_Rest% & EXIT /B !ERRORLEVEL!
IF /I "%Input_Command%"=="list" CALL "%Local_Root%Leprechaun-List.bat" %Input_Rest% & EXIT /B !ERRORLEVEL!
IF /I "%Input_Command%"=="version" CALL "%Local_Root%Leprechaun-Version.bat" %Input_Rest% & EXIT /B !ERRORLEVEL!
IF /I "%Input_Command%"=="tools" CALL "%Local_Root%Leprechaun-Tools.bat" %Input_Rest% & EXIT /B !ERRORLEVEL!
IF /I "%Input_Command%"=="integrity" CALL "%Local_Root%Leprechaun-Integrity.bat" %Input_Rest% & EXIT /B !ERRORLEVEL!
IF /I "%Input_Command%"=="instances" CALL "%Local_Root%Leprechaun-Instances.bat" %Input_Rest% & EXIT /B !ERRORLEVEL!
ECHO Unknown command: %Input_Command%. Expected edit, build, index, clean, gui, list, version, tools, integrity or instances
EXIT /B 1

:: IF /I "%Input_Command%"=="exec" (
::     SET "Input_Org=%~2"
::     SET "Input_Suite=%~3"
::     SET "Input_Module=%~4"
::     SET "Input_Action=%~5"`
::     SET "Input_Args="
::     SET "Input_Flags="
:: 
::     :: CALL FnEtcFlags -p "!Input_Org!" "!Input_Suite!" "!Input_Module!" "!Input_Action!" -a %*
::     :: CALL FnEtcDispatch global "!Input_Org!" "!Input_Suite!" "!Input_Module!" "!Input_Action!" !Output_FnEtcFlags_Args! !Output_FnEtcFlags_Flags!
::     CALL FnEtcFlags -p -a %*
::     CALL FnEtcDispatch global !Output_FnEtcFlags_Args! !Output_FnEtcFlags_Flags!
:: ) ELSE IF /I "%Input_Command%"=="function" (
::     SET "Input_Submodule=%~2"
::     SET "Input_Action=%~3"
::     SET "Input_Args="
::     SET "Input_Flags="
:: 
::     CALL FnEtcFlags -p function "!Input_Submodule!" "!Input_Action!" -a %*
::     CALL "FnEtc!Input_Submodule!!Input_Action!" !Output_FnEtcFlags_Args! !Output_FnEtcFlags_Flags!
:: ) ELSE IF /I "%Input_Command%"=="edit" (
::     CALL CODE "C:\Envrionments\Dev\ConsideraDev\SoftwareDev\Sources\Leprechaun.Cli\"
:: ) ELSE IF /I "%Input_Command%"=="build" (
::     CALL FnExternalBootstrapShortcuts
:: ) ELSE (
::     CALL FnEtcLogError Leprechaun "Unknown command %Input_Command%. Expected exec, function or edit"
::     EXIT /B 1
:: )

EXIT /B 0
