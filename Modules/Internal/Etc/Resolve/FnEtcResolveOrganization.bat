:: FnEtcResolveOrganization <OrgId>
:: -- Resolves an organization in O(1) from the cache index. On a miss, an indexed
:: -- organization list means the organization is unknown; otherwise the index is
:: -- missing and FnEtcDataOrganizations warns and reads the CSV.
:: -- Output:
:: --   Output_Resolved_OrgId            (OrganizationCommandIdentifier) command identifier
:: --   Output_Resolved_OrgIdentifier    (OrganizationFriendlyIdentifier) directory name
:: --   Output_Resolved_OrgName          (OrganizationFriendlyName) friendly name
:: --   Output_Resolved_OrgDescription   (OrganizationDescription) description
:: --   Output_Resolved_OrgRootPath      (OrganizationRootPath) root path

@ECHO OFF

:: INPUT
SET "Input_OrgId=%~1"

IF NOT DEFINED Input_OrgId CALL FnEtcLogError %~n0 "Missing required argument <OrgId>" & EXIT /B 1

:: CACHE
SET "Local_OrgMiss="
CALL FnEtcCacheGet OrgId "[%Input_OrgId%]" || SET "Local_OrgMiss=1"
IF NOT DEFINED Local_OrgMiss CALL FnEtcCacheGet OrgIdentifier "[%Input_OrgId%]" || SET "Local_OrgMiss=1"
IF NOT DEFINED Local_OrgMiss CALL FnEtcCacheGet OrgName "[%Input_OrgId%]" || SET "Local_OrgMiss=1"
IF NOT DEFINED Local_OrgMiss CALL FnEtcCacheGet OrgDescription "[%Input_OrgId%]" || SET "Local_OrgMiss=1"
IF NOT DEFINED Local_OrgMiss CALL FnEtcCacheGet OrgRootPath "[%Input_OrgId%]" || SET "Local_OrgMiss=1"

IF NOT DEFINED Local_OrgMiss (
    SET "Output_Resolved_OrgId=%Output_Cache_OrgId%"
    SET "Output_Resolved_OrgIdentifier=%Output_Cache_OrgIdentifier%"
    SET "Output_Resolved_OrgName=%Output_Cache_OrgName%"
    SET "Output_Resolved_OrgDescription=%Output_Cache_OrgDescription%"
    SET "Output_Resolved_OrgRootPath=%Output_Cache_OrgRootPath%"
    EXIT /B 0
)
SET "Local_OrgMiss="

:: UNKNOWN: the organization list is indexed but this organization is not in it.
CALL FnEtcCacheGet Orgs && (CALL FnEtcLogError %~n0 "Unknown organization %Input_OrgId%" & EXIT /B 1)

:: FALLBACK: no index, so read the organizations (warns once and reads the CSV).
CALL FnEtcDataOrganizations

:: MAPPING
:: Indexed through %%n and delayed expansion rather than CALL SET "%%Output_...%%": a
:: FOR variable named O (this loop's or a caller's) would be substituted into that text.
SETLOCAL EnableDelayedExpansion
SET "Local_OrgId="
SET "Local_Index=0"
FOR %%x IN (%Output_Data_Orgs%) DO (
    IF NOT DEFINED Local_OrgId (
        IF /I NOT "%Input_OrgId%"=="%%x" (
            SET /A Local_Index+=1
        ) ELSE FOR %%n IN (!Local_Index!) DO (
            SET "Local_OrgId=%%x"
            SET "Local_OrgIdentifier=!Output_Data_Org%%nIdentifier!"
            SET "Local_OrgName=!Output_Data_Org%%nName!"
            SET "Local_OrgDescription=!Output_Data_Org%%nDescription!"
            SET "Local_OrgRootPath=!Output_Data_Org%%nRootPath!"
        )
    )
)

ENDLOCAL ^
    & SET "Output_Resolved_OrgId=%Local_OrgId%" ^
    & SET "Output_Resolved_OrgIdentifier=%Local_OrgIdentifier%" ^
    & SET "Output_Resolved_OrgName=%Local_OrgName%" ^
    & SET "Output_Resolved_OrgDescription=%Local_OrgDescription%" ^
    & SET "Output_Resolved_OrgRootPath=%Local_OrgRootPath%"

IF NOT DEFINED Output_Resolved_OrgId CALL FnEtcLogError %~n0 "Unknown organization %Input_OrgId%" & EXIT /B 1

EXIT /B 0
