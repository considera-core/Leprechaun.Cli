:: FnEtcResolveProject <OrgId> <SuiteId> <ProjectId>
:: -- Resolves a project in O(1) from the cache index. On a miss, an indexed project list
:: -- means the project is unknown; otherwise the index is missing and FnEtcDataProjects
:: -- warns and reads the CSV.
:: -- Output:
:: --   Output_Resolved_ProjectId            (ProjectIdentifier) command identifier
:: --   Output_Resolved_ProjectIdentifier    (ProjectFriendlyIdentifier) directory name
:: --   Output_Resolved_ProjectFrameworkId   (ProjectFrameworkIdentifier) framework identifier
:: --   Output_Resolved_ProjectName          (ProjectFriendlyName) friendly name
:: --   Output_Resolved_ProjectType          (ProjectType) Server, Client or Misc
:: --   Output_Resolved_ProjectDescription   (ProjectDescription) description of the project
:: --   Output_Resolved_ProjectRootPath      (RootPath) path to the project root, relative to the suite
:: --   Output_Resolved_ProjectHomeBranch    (ProjectHomeBranch) home branch
:: --   Output_Resolved_ProjectIsExternal    (IsExternal) true or false
:: --   Output_Resolved_ProjectAwsProfile    (AwsProfile) AWS profile name, or NULL / blank for the project identifier
:: --   Output_Resolved_ProjectNgLaunchScript   (NgLaunchScript) npm script that serves the Angular app, or NULL
:: --   Output_Resolved_ProjectNgInstallScript  (NgInstallScript) npm script that installs the Angular app, or NULL
:: --   Output_Resolved_ProjectNgTestScript     (NgTestScript) npm script that tests the Angular app, or NULL
:: --   Output_Resolved_ProjectServerRootPath   (ProjectServerRootPath) server root relative to the project, or NULL
:: --   Output_Resolved_ProjectClientRootPath   (ProjectClientRootPath) client root relative to the project, or NULL
:: --   Output_Resolved_ProjectDotEnvPath       (ProjectDotEnvPath) .env file relative to the project or absolute, or NULL

@ECHO OFF

:: INPUT
SET "Input_OrgId=%~1"
SET "Input_SuiteId=%~2"
SET "Input_ProjectId=%~3"

IF NOT DEFINED Input_OrgId CALL FnEtcLogError %~n0 "Missing required argument <OrgId>" & EXIT /B 1
IF NOT DEFINED Input_SuiteId CALL FnEtcLogError %~n0 "Missing required argument <SuiteId>" & EXIT /B 1
IF NOT DEFINED Input_ProjectId CALL FnEtcLogError %~n0 "Missing required argument <ProjectId>" & EXIT /B 1

:: CACHE
SET "Local_ProjectMiss="
SET "Local_ProjectSelector=[%Input_OrgId%][%Input_SuiteId%][%Input_ProjectId%]"
FOR %%F IN (Id Identifier FrameworkId Name Type Description RootPath HomeBranch IsExternal) DO (
    IF NOT DEFINED Local_ProjectMiss CALL FnEtcCacheGet Project%%F "%Local_ProjectSelector%" || SET "Local_ProjectMiss=1"
)
SET "Local_ProjectSelector="

IF NOT DEFINED Local_ProjectMiss (
    SET "Output_Resolved_ProjectId=%Output_Cache_ProjectId%"
    SET "Output_Resolved_ProjectIdentifier=%Output_Cache_ProjectIdentifier%"
    SET "Output_Resolved_ProjectFrameworkId=%Output_Cache_ProjectFrameworkId%"
    SET "Output_Resolved_ProjectName=%Output_Cache_ProjectName%"
    SET "Output_Resolved_ProjectType=%Output_Cache_ProjectType%"
    SET "Output_Resolved_ProjectDescription=%Output_Cache_ProjectDescription%"
    SET "Output_Resolved_ProjectRootPath=%Output_Cache_ProjectRootPath%"
    SET "Output_Resolved_ProjectHomeBranch=%Output_Cache_ProjectHomeBranch%"
    SET "Output_Resolved_ProjectIsExternal=%Output_Cache_ProjectIsExternal%"
    :: Optional, so an index built before these columns still resolves (as blank)
    FOR %%F IN (AwsProfile NgLaunchScript NgInstallScript NgTestScript ServerRootPath ClientRootPath DotEnvPath) DO CALL :OPTIONAL %%F
    EXIT /B 0
)
SET "Local_ProjectMiss="

:: UNKNOWN: the project list of this suite is indexed but this project is not in it.
CALL FnEtcCacheGet Projects "[%Input_OrgId%][%Input_SuiteId%]" && (CALL FnEtcLogError %~n0 "Unknown project %Input_ProjectId%" & EXIT /B 1)

:: FALLBACK: no index, so read the projects (warns once and reads the CSV).
CALL FnEtcDataProjects "%Input_OrgId%" "%Input_SuiteId%"

:: MAPPING
:: Indexed through %%n and delayed expansion rather than CALL SET "%%Output_...%%": a
:: caller's FOR variable named O would be substituted into that text.
SETLOCAL EnableDelayedExpansion
SET "Local_ProjectId="
SET "Local_Index=0"
FOR %%x IN (%Output_Data_Projects%) DO (
    IF NOT DEFINED Local_ProjectId (
        IF /I NOT "%Input_ProjectId%"=="%%x" (
            SET /A Local_Index+=1
        ) ELSE FOR %%n IN (!Local_Index!) DO (
            SET "Local_ProjectId=%%x"
            SET "Local_ProjectIdentifier=!Output_Data_Project%%nIdentifier!"
            SET "Local_ProjectFrameworkId=!Output_Data_Project%%nFrameworkId!"
            SET "Local_ProjectName=!Output_Data_Project%%nName!"
            SET "Local_ProjectType=!Output_Data_Project%%nType!"
            SET "Local_ProjectDescription=!Output_Data_Project%%nDescription!"
            SET "Local_ProjectHomeBranch=!Output_Data_Project%%nHomeBranch!"
            SET "Local_ProjectIsExternal=!Output_Data_Project%%nIsExternal!"
            SET "Local_ProjectAwsProfile=!Output_Data_Project%%nAwsProfile!"
            SET "Local_ProjectRootPath=!Output_Data_Project%%nRootPath!"
            SET "Local_ProjectNgLaunchScript=!Output_Data_Project%%nNgLaunchScript!"
            SET "Local_ProjectNgInstallScript=!Output_Data_Project%%nNgInstallScript!"
            SET "Local_ProjectNgTestScript=!Output_Data_Project%%nNgTestScript!"
            SET "Local_ProjectServerRootPath=!Output_Data_Project%%nServerRootPath!"
            SET "Local_ProjectClientRootPath=!Output_Data_Project%%nClientRootPath!"
            SET "Local_ProjectDotEnvPath=!Output_Data_Project%%nDotEnvPath!"
        )
    )
)

ENDLOCAL ^
    & SET "Output_Resolved_ProjectId=%Local_ProjectId%" ^
    & SET "Output_Resolved_ProjectIdentifier=%Local_ProjectIdentifier%" ^
    & SET "Output_Resolved_ProjectFrameworkId=%Local_ProjectFrameworkId%" ^
    & SET "Output_Resolved_ProjectName=%Local_ProjectName%" ^
    & SET "Output_Resolved_ProjectType=%Local_ProjectType%" ^
    & SET "Output_Resolved_ProjectDescription=%Local_ProjectDescription%" ^
    & SET "Output_Resolved_ProjectHomeBranch=%Local_ProjectHomeBranch%" ^
    & SET "Output_Resolved_ProjectIsExternal=%Local_ProjectIsExternal%" ^
    & SET "Output_Resolved_ProjectAwsProfile=%Local_ProjectAwsProfile%" ^
    & SET "Output_Resolved_ProjectRootPath=%Local_ProjectRootPath%" ^
    & SET "Output_Resolved_ProjectNgLaunchScript=%Local_ProjectNgLaunchScript%" ^
    & SET "Output_Resolved_ProjectNgInstallScript=%Local_ProjectNgInstallScript%" ^
    & SET "Output_Resolved_ProjectNgTestScript=%Local_ProjectNgTestScript%" ^
    & SET "Output_Resolved_ProjectServerRootPath=%Local_ProjectServerRootPath%" ^
    & SET "Output_Resolved_ProjectClientRootPath=%Local_ProjectClientRootPath%" ^
    & SET "Output_Resolved_ProjectDotEnvPath=%Local_ProjectDotEnvPath%"

IF NOT DEFINED Output_Resolved_ProjectId CALL FnEtcLogError %~n0 "Unknown project %Input_ProjectId%" & EXIT /B 1

EXIT /B 0

:: OPTIONAL <Field>
:: Kept out of a FOR body: a caller's FOR variable named O would otherwise be substituted
:: into %Output_Cache_...% here.
:OPTIONAL
    SET "Output_Cache_Project%1="
    CALL FnEtcCacheGet Project%1 "[%Input_OrgId%][%Input_SuiteId%][%Input_ProjectId%]"
    CALL SET "Output_Resolved_Project%1=%%Output_Cache_Project%1%%"
    EXIT /B 0
