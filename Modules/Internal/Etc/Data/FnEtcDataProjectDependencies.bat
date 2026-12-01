:: FnEtcDataProjectDependencies <OrgId> <SuiteId> <ProjectId> [--index]
:: -- Reads the dependencies of a project from the cache index. When the index is missing,
:: -- warns and reads Projects.Dependencies.csv (ProjectIdentifier,DependencyIdentifier,CheckFirst)
:: -- instead. With --index, reads the CSV and writes the values into the cache index (see
:: -- Leprechaun-Index), empty values included, so a project with no dependencies is a hit.
:: -- Output:
:: --   Output_Data_ProjectDependencies             (ProjectIdentifier[]) space separated dependency identifiers, in file order
:: --   Output_Data_ProjectDependenciesCount        (Integer) count of dependencies
:: --   Output_Data_ProjectDependenciesCheckFirst   (ProjectIdentifier[]) the subset flagged CheckFirst=true
:: -- Cache keys:
:: --   ProjectDependencies{,Count,CheckFirst}[<OrgId>][<SuiteId>][<ProjectId>]

@ECHO OFF

:: INPUT
SET "Input_OrgId=%~1"
SET "Input_SuiteId=%~2"
SET "Input_ProjectId=%~3"
SET "Local_DependenciesIndexMode="
IF /I "%~4"=="--index" SET "Local_DependenciesIndexMode=1"

IF NOT DEFINED Input_OrgId CALL FnEtcLogError %~n0 "Missing required argument ^<OrgId^>" & EXIT /B 1
IF NOT DEFINED Input_SuiteId CALL FnEtcLogError %~n0 "Missing required argument ^<SuiteId^>" & EXIT /B 1
IF NOT DEFINED Input_ProjectId CALL FnEtcLogError %~n0 "Missing required argument ^<ProjectId^>" & EXIT /B 1

SET "Output_Data_ProjectDependencies="
SET "Output_Data_ProjectDependenciesCount=0"
SET "Output_Data_ProjectDependenciesCheckFirst="
SET "Local_Selector=[%Input_OrgId%][%Input_SuiteId%][%Input_ProjectId%]"

IF DEFINED Local_DependenciesIndexMode GOTO CSV

:: CACHE
CALL FnEtcCacheGet ProjectDependencies "%Local_Selector%" || (CALL FnEtcCacheMiss %~n0 "Projects.Dependencies.csv" & GOTO CSV)
SET "Output_Data_ProjectDependencies=%Output_Cache_ProjectDependencies%"
CALL FnEtcCacheGet ProjectDependenciesCount "%Local_Selector%"
IF DEFINED Output_Cache_ProjectDependenciesCount SET "Output_Data_ProjectDependenciesCount=%Output_Cache_ProjectDependenciesCount%"
CALL FnEtcCacheGet ProjectDependenciesCheckFirst "%Local_Selector%"
SET "Output_Data_ProjectDependenciesCheckFirst=%Output_Cache_ProjectDependenciesCheckFirst%"
GOTO DONE

:CSV
:: RESOLVE
CALL FnEtcResolveOrganization "%Input_OrgId%"
IF ERRORLEVEL 1 SET "Local_DependenciesIndexMode=" & EXIT /B 1
CALL FnEtcResolveSuite "%Input_OrgId%" "%Input_SuiteId%"
IF ERRORLEVEL 1 SET "Local_DependenciesIndexMode=" & EXIT /B 1

:: MAPPING(A: ProjectId, B: DependencyId, C: CheckFirst)
SET "Local_DataFile=%~dp0..\..\..\..\Data\Organizations\%Output_Resolved_OrgIdentifier%\%Output_Resolved_SuiteIdentifier%\Projects.Dependencies.csv"

:: No file means no dependencies, which is valid.
IF NOT EXIST "%Local_DataFile%" GOTO WRITE

FOR /F "usebackq skip=1 tokens=1-3 delims=, eol=#" %%A IN ("%Local_DataFile%") DO (
    IF /I "%%A"=="%Input_ProjectId%" (
        IF DEFINED Output_Data_ProjectDependencies CALL SET "Output_Data_ProjectDependencies=%%Output_Data_ProjectDependencies%% %%B"
        IF NOT DEFINED Output_Data_ProjectDependencies SET "Output_Data_ProjectDependencies=%%B"
        SET /A Output_Data_ProjectDependenciesCount+=1
        IF /I "%%C"=="true" (
            IF DEFINED Output_Data_ProjectDependenciesCheckFirst CALL SET "Output_Data_ProjectDependenciesCheckFirst=%%Output_Data_ProjectDependenciesCheckFirst%% %%B"
            IF NOT DEFINED Output_Data_ProjectDependenciesCheckFirst SET "Output_Data_ProjectDependenciesCheckFirst=%%B"
        )
    )
)

:WRITE
IF DEFINED Local_DependenciesIndexMode (
    CALL FnEtcCacheSet "ProjectDependencies%Local_Selector%" "%Output_Data_ProjectDependencies%"
    CALL FnEtcCacheSet "ProjectDependenciesCount%Local_Selector%" "%Output_Data_ProjectDependenciesCount%"
    CALL FnEtcCacheSet "ProjectDependenciesCheckFirst%Local_Selector%" "%Output_Data_ProjectDependenciesCheckFirst%"
)

:DONE
SET "Local_DependenciesIndexMode="
SET "Local_Selector="
EXIT /B 0
