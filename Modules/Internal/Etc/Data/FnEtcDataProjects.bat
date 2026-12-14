:: FnEtcDataProjects <OrgId> <SuiteId> [--index]
:: -- Reads the projects of a suite from the cache index. When the index is missing, warns
:: -- and reads Projects.csv instead. With --index, reads Projects.csv and writes every
:: -- value into the cache index (see Leprechaun-Index).
:: -- Output:
:: --   Output_Data_Projects                     (ProjectIdentifier[]) space separated identifiers
:: --   Output_Data_ProjectsInternal             (ProjectIdentifier[]) the subset with IsExternal false
:: --   Output_Data_ProjectsExternal             (ProjectIdentifier[]) the subset with IsExternal true
:: --   Output_Data_ProjectsCount                (Computed) number of projects
:: --   Output_Data_ProjectsSuiteId              (FK) the suite these projects were read for
:: --   Output_Data_Project<Index>Id             (ProjectIdentifier) command identifier
:: --   Output_Data_Project<Index>Identifier     (ProjectFriendlyIdentifier) directory name
:: --   Output_Data_Project<Index>FrameworkId    (ProjectFrameworkIdentifier) framework identifier
:: --   Output_Data_Project<Index>Name           (ProjectFriendlyName) friendly name
:: --   Output_Data_Project<Index>Type           (ProjectType) Client, Server, Fullstack, Lambda, Unity or Misc
:: --   Output_Data_Project<Index>Description    (ProjectDescription) description of the project
:: --   Output_Data_Project<Index>RootPath       (ProjectRootPath) root path, relative to the suite
:: --   Output_Data_Project<Index>HomeBranch     (ProjectHomeBranch) the branch considered as the home branch for the project
:: --   Output_Data_Project<Index>IsExternal     (IsExternal) true or false
:: --   Output_Data_Project<Index>AwsProfile     (AwsProfile) AWS profile name, or NULL / blank for the project identifier
:: --   Output_Data_Project<Index>NgLaunchScript (NgLaunchScript) npm script that serves the Angular app, or NULL
:: --   Output_Data_Project<Index>NgInstallScript (NgInstallScript) npm script that installs the Angular app, or NULL
:: --   Output_Data_Project<Index>NgTestScript   (NgTestScript) npm script that tests the Angular app, or NULL
:: --   Output_Data_Project<Index>ServerRootPath (ProjectServerRootPath) server root, relative to the project, or NULL for the project root
:: --   Output_Data_Project<Index>ClientRootPath (ProjectClientRootPath) client root, relative to the project, or NULL for the project root
:: --   Output_Data_Project<Index>DotEnvPath     (ProjectDotEnvPath) .env file the server loads, relative to the project or absolute, or NULL to search
:: --   Output_Data_Project<Index>SuiteId        (FK) owning suite command identifier
:: -- Cache keys:
:: --   Projects{,Internal,External,Count}[<OrgId>][<SuiteId>],
:: --   Project{Id,Identifier,FrameworkId,Name,Type,Description,RootPath,HomeBranch,IsExternal,AwsProfile,
:: --           NgLaunchScript,NgInstallScript,NgTestScript,ServerRootPath,ClientRootPath,DotEnvPath,SuiteId}[<OrgId>][<SuiteId>][<ProjectId>]

@ECHO OFF

:: INPUT
SET "Input_OrgId=%~1"
SET "Input_SuiteId=%~2"
SET "Local_ProjectsIndexMode="
IF /I "%~3"=="--index" SET "Local_ProjectsIndexMode=1"

IF NOT DEFINED Input_OrgId CALL FnEtcLogError %~n0 "Missing required argument ^<OrgId^>" & EXIT /B 1
IF NOT DEFINED Input_SuiteId CALL FnEtcLogError %~n0 "Missing required argument ^<SuiteId^>" & EXIT /B 1

SET "Output_Data_Projects="
SET "Output_Data_ProjectsInternal="
SET "Output_Data_ProjectsExternal="
SET "Output_Data_ProjectsCount=0"

IF DEFINED Local_ProjectsIndexMode GOTO CSV

:: CACHE
CALL FnEtcCacheGet Projects "[%Input_OrgId%][%Input_SuiteId%]" || (CALL FnEtcCacheMiss %~n0 "Projects.csv" & GOTO CSV)
SET "Output_Data_Projects=%Output_Cache_Projects%"
CALL FnEtcCacheGet ProjectsInternal "[%Input_OrgId%][%Input_SuiteId%]"
SET "Output_Data_ProjectsInternal=%Output_Cache_ProjectsInternal%"
CALL FnEtcCacheGet ProjectsExternal "[%Input_OrgId%][%Input_SuiteId%]"
SET "Output_Data_ProjectsExternal=%Output_Cache_ProjectsExternal%"
FOR %%a IN (%Output_Data_Projects%) DO CALL :FROMCACHE "%%a"
SET "Output_Data_ProjectsSuiteId=%Input_SuiteId%"
GOTO DONE

:FROMCACHE <ProjectId>
    SET "Local_Prefix=Output_Data_Project%Output_Data_ProjectsCount%"
    SET "Local_Selector=[%Input_OrgId%][%Input_SuiteId%][%~1]"
    SET "%Local_Prefix%Id=%~1"
    FOR %%F IN (Identifier FrameworkId Name Type Description RootPath HomeBranch IsExternal AwsProfile NgLaunchScript NgInstallScript NgTestScript ServerRootPath ClientRootPath DotEnvPath) DO CALL :FIELD %%F
    SET "%Local_Prefix%SuiteId=%Input_SuiteId%"
    SET /A Output_Data_ProjectsCount+=1
    SET "Local_Prefix="
    SET "Local_Selector="
    EXIT /B 0

:FIELD <Field>
    :: Cleared first: a field missing from an older index reads as empty, not as the last project's value
    SET "Output_Cache_Project%1="
    CALL FnEtcCacheGet Project%1 "%Local_Selector%"
    CALL SET "%Local_Prefix%%1=%%Output_Cache_Project%1%%"
    EXIT /B 0

:CSV
:: RESOLVE
CALL FnEtcResolveOrganization "%Input_OrgId%"
IF ERRORLEVEL 1 SET "Local_ProjectsIndexMode=" & EXIT /B 1
CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
IF ERRORLEVEL 1 SET "Local_ProjectsIndexMode=" & EXIT /B 1

:: MAPPING(A: Id, B: Identifier, C: FrameworkId, D: Name, E: Type, F: Description, G: RootPath, H: HomeBranch,
::         I: IsExternal, J: AwsProfile, K: NgLaunchScript, L: NgInstallScript, M: NgTestScript,
::         N: ServerRootPath, O: ClientRootPath, P: DotEnvPath)
:: Each row goes through :ROW, which fills empty fields with NULL before splitting, because
:: FOR /F collapses empty fields and would shift every column after one.
SET "Local_DataPath=%~dp0..\..\..\..\Data\Organizations\%Output_Resolved_OrgIdentifier%\%Output_Resolved_SuiteIdentifier%\Projects.csv"
FOR /F "usebackq skip=1 delims= eol=#" %%a IN ("%Local_DataPath%") DO CALL :ROW "%%a"
IF DEFINED Local_ProjectsIndexMode (
    CALL FnEtcCacheSet "Projects[%Input_OrgId%][%Input_SuiteId%]" "%Output_Data_Projects%"
    CALL FnEtcCacheSet "ProjectsInternal[%Input_OrgId%][%Input_SuiteId%]" "%Output_Data_ProjectsInternal%"
    CALL FnEtcCacheSet "ProjectsExternal[%Input_OrgId%][%Input_SuiteId%]" "%Output_Data_ProjectsExternal%"
    CALL FnEtcCacheSet "ProjectsCount[%Input_OrgId%][%Input_SuiteId%]" "%Output_Data_ProjectsCount%"
)

IF NOT DEFINED Output_Data_Projects CALL FnEtcLogWarning %~n0 "No projects found in %Local_DataPath%" & SET "Local_ProjectsIndexMode=" & EXIT /B 1

SET "Output_Data_ProjectsSuiteId=%Input_SuiteId%"
GOTO DONE

:: ROW <Line>
:ROW
    SET "Local_Row=%~1"
    IF NOT DEFINED Local_Row EXIT /B 0
    :: Twice, because one pass over ",,," only fills every other gap.
    SET "Local_Row=%Local_Row:,,=,NULL,%"
    SET "Local_Row=%Local_Row:,,=,NULL,%"
    IF "%Local_Row:~-1%"=="," SET "Local_Row=%Local_Row%NULL"
    FOR /F "tokens=1-16 delims=," %%a IN ("%Local_Row%") DO (
        SET "Local_RowId=%%a"
        SET "Local_RowIdentifier=%%b"
        SET "Local_RowFrameworkId=%%c"
        SET "Local_RowName=%%d"
        SET "Local_RowType=%%e"
        SET "Local_RowDescription=%%f"
        SET "Local_RowRootPath=%%g"
        SET "Local_RowHomeBranch=%%h"
        SET "Local_RowIsExternal=%%i"
        SET "Local_RowAwsProfile=%%j"
        SET "Local_RowNgLaunchScript=%%k"
        SET "Local_RowNgInstallScript=%%l"
        SET "Local_RowNgTestScript=%%m"
        SET "Local_RowServerRootPath=%%n"
        SET "Local_RowClientRootPath=%%o"
        SET "Local_RowDotEnvPath=%%p"
    )
    SET "Local_Row="
    :: Columns a row leaves off the end read as NULL, so older files still load.
    FOR %%F IN (AwsProfile NgLaunchScript NgInstallScript NgTestScript ServerRootPath ClientRootPath DotEnvPath) DO CALL :DEFAULTNULL %%F

    IF DEFINED Output_Data_Projects SET "Output_Data_Projects=%Output_Data_Projects% %Local_RowId%"
    IF NOT DEFINED Output_Data_Projects SET "Output_Data_Projects=%Local_RowId%"
    IF /I "%Local_RowIsExternal%"=="true" (
        IF DEFINED Output_Data_ProjectsExternal CALL SET "Output_Data_ProjectsExternal=%%Output_Data_ProjectsExternal%% %Local_RowId%"
        IF NOT DEFINED Output_Data_ProjectsExternal SET "Output_Data_ProjectsExternal=%Local_RowId%"
    ) ELSE (
        IF DEFINED Output_Data_ProjectsInternal CALL SET "Output_Data_ProjectsInternal=%%Output_Data_ProjectsInternal%% %Local_RowId%"
        IF NOT DEFINED Output_Data_ProjectsInternal SET "Output_Data_ProjectsInternal=%Local_RowId%"
    )
    SET "Local_Prefix=Output_Data_Project%Output_Data_ProjectsCount%"
    FOR %%F IN (Id Identifier FrameworkId Name Type Description RootPath HomeBranch IsExternal AwsProfile NgLaunchScript NgInstallScript NgTestScript ServerRootPath ClientRootPath DotEnvPath) DO (
        CALL SET "%Local_Prefix%%%F=%%Local_Row%%F%%"
        IF DEFINED Local_ProjectsIndexMode CALL FnEtcCacheSet "Project%%F[%Input_OrgId%][%Input_SuiteId%][%Local_RowId%]" "%%Local_Row%%F%%"
    )
    SET "%Local_Prefix%SuiteId=%Input_SuiteId%"
    IF DEFINED Local_ProjectsIndexMode CALL FnEtcCacheSet "ProjectSuiteId[%Input_OrgId%][%Input_SuiteId%][%Local_RowId%]" "%Input_SuiteId%"
    SET /A Output_Data_ProjectsCount+=1
    SET "Local_Prefix="
    FOR %%F IN (Id Identifier FrameworkId Name Type Description RootPath HomeBranch IsExternal AwsProfile NgLaunchScript NgInstallScript NgTestScript ServerRootPath ClientRootPath DotEnvPath) DO SET "Local_Row%%F="
    EXIT /B 0

:: DEFAULTNULL <Field>
:DEFAULTNULL
    IF NOT DEFINED Local_Row%1 SET "Local_Row%1=NULL"
    EXIT /B 0

:DONE
SET "Local_ProjectsIndexMode="
EXIT /B 0
