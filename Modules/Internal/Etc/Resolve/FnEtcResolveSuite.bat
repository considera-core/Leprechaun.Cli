:: FnEtcResolveSuite <OrgId> <SuiteId>
:: -- Resolves a suite in O(1) from the cache index. On a miss, an indexed suite list
:: -- means the suite is unknown; otherwise the index is missing and FnEtcDataSuites
:: -- warns and reads the CSV.
:: -- Output:
:: --   Output_Resolved_SuiteId              (SuiteCommandIdentifier) command identifier
:: --   Output_Resolved_SuiteIdentifier      (SuiteFriendlyIdentifier) directory name
:: --   Output_Resolved_SuiteName            (SuiteFriendlyName) friendly name
:: --   Output_Resolved_SuiteRootPath        (SuiteRootPath) absolute path to the suite root
:: --   Output_Resolved_SuiteActive          (SuiteIsActive) true or false
:: --   Output_Resolved_SuiteOrgId           (FK) owning organization command identifier
:: -- Dependencies:
:: --   FnEtcCacheGet
:: --   FnEtcDataSuites (fallback without an index)
:: --     FnEtcResolveOrganization

@ECHO OFF

:: INPUT
SET "Input_OrgId=%~1"
SET "Input_SuiteId=%~2"

IF NOT DEFINED Input_OrgId CALL FnEtcLogError %~n0 "Missing required argument <OrgId>" & EXIT /B 1
IF NOT DEFINED Input_SuiteId CALL FnEtcLogError %~n0 "Missing required argument <SuiteId>" & EXIT /B 1

:: CACHE
SET "Local_SuiteMiss="
CALL FnEtcCacheGet SuiteId "[%Input_OrgId%][%Input_SuiteId%]" || SET "Local_SuiteMiss=1"
IF NOT DEFINED Local_SuiteMiss CALL FnEtcCacheGet SuiteIdentifier "[%Input_OrgId%][%Input_SuiteId%]" || SET "Local_SuiteMiss=1"
IF NOT DEFINED Local_SuiteMiss CALL FnEtcCacheGet SuiteName "[%Input_OrgId%][%Input_SuiteId%]" || SET "Local_SuiteMiss=1"
IF NOT DEFINED Local_SuiteMiss CALL FnEtcCacheGet SuiteRootPath "[%Input_OrgId%][%Input_SuiteId%]" || SET "Local_SuiteMiss=1"
IF NOT DEFINED Local_SuiteMiss CALL FnEtcCacheGet SuiteActive "[%Input_OrgId%][%Input_SuiteId%]" || SET "Local_SuiteMiss=1"

IF NOT DEFINED Local_SuiteMiss (
    SET "Output_Resolved_SuiteId=%Output_Cache_SuiteId%"
    SET "Output_Resolved_SuiteIdentifier=%Output_Cache_SuiteIdentifier%"
    SET "Output_Resolved_SuiteName=%Output_Cache_SuiteName%"
    SET "Output_Resolved_SuiteRootPath=%Output_Cache_SuiteRootPath%"
    SET "Output_Resolved_SuiteActive=%Output_Cache_SuiteActive%"
    SET "Output_Resolved_SuiteOrgId=%Input_OrgId%"
    EXIT /B 0
)
SET "Local_SuiteMiss="

:: UNKNOWN: the suite list of this organization is indexed but this suite is not in it.
CALL FnEtcCacheGet Suites "[%Input_OrgId%]" && (CALL FnEtcLogError %~n0 "Unknown suite %Input_SuiteId%" & EXIT /B 1)

:: FALLBACK: no index, so read the suites (warns once and reads the CSV).
CALL FnEtcDataSuites "%Input_OrgId%"

:: MAPPING
:: Indexed through %%n and delayed expansion rather than CALL SET "%%Output_...%%": a
:: caller's FOR variable named O would be substituted into that text.
SETLOCAL EnableDelayedExpansion
SET "Local_SuiteId="
SET "Local_Index=0"
FOR %%x IN (%Output_Data_Suites%) DO (
    IF NOT DEFINED Local_SuiteId (
        IF /I NOT "%Input_SuiteId%"=="%%x" (
            SET /A Local_Index+=1
        ) ELSE FOR %%n IN (!Local_Index!) DO (
            SET "Local_SuiteId=%%x"
            SET "Local_SuiteIdentifier=!Output_Data_Suite%%nIdentifier!"
            SET "Local_SuiteName=!Output_Data_Suite%%nName!"
            SET "Local_SuiteRootPath=!Output_Data_Suite%%nRootPath!"
            SET "Local_SuiteActive=!Output_Data_Suite%%nActive!"
            SET "Local_SuiteOrgId=%Input_OrgId%"
        )
    )
)

ENDLOCAL ^
    & SET "Output_Resolved_SuiteId=%Local_SuiteId%" ^
    & SET "Output_Resolved_SuiteIdentifier=%Local_SuiteIdentifier%" ^
    & SET "Output_Resolved_SuiteName=%Local_SuiteName%" ^
    & SET "Output_Resolved_SuiteRootPath=%Local_SuiteRootPath%" ^
    & SET "Output_Resolved_SuiteActive=%Local_SuiteActive%" ^
    & SET "Output_Resolved_SuiteOrgId=%Local_SuiteOrgId%"

IF NOT DEFINED Output_Resolved_SuiteId CALL FnEtcLogError %~n0 "Unknown suite %Input_SuiteId%" & EXIT /B 1

EXIT /B 0
