:: FnEtcDataOrganizations [--index]
:: -- Reads the organizations from the cache index. When the index is missing, warns and
:: -- reads Organizations.csv instead. With --index, reads Organizations.csv and writes
:: -- every value into the cache index (see Leprechaun-Index).
:: -- Output:
:: --   Output_Data_Orgs                        (OrganizationCommandIdentifier[]) space separated command identifiers
:: --   Output_Data_OrgsCount               (Computed) number of organizations
:: --   Output_Data_Org<Index>Id            (OrganizationCommandIdentifier) command identifier
:: --   Output_Data_Org<Index>Identifier    (OrganizationFriendlyIdentifier) directory name
:: --   Output_Data_Org<Index>Name          (OrganizationFriendlyName) friendly name
:: --   Output_Data_Org<Index>Description   (OrganizationDescription) description
:: --   Output_Data_Org<Index>RootPath      (OrganizationRootPath) root path
:: -- Cache keys:
:: --   Orgs, OrgsCount, Org{Id,Identifier,Name,Description,RootPath}[<OrgId>]

@ECHO OFF

SET "Local_OrgsIndexMode="
IF /I "%~1"=="--index" SET "Local_OrgsIndexMode=1"

SET "Output_Data_Orgs="
SET "Output_Data_OrgsCount=0"

IF DEFINED Local_OrgsIndexMode GOTO CSV

:: CACHE
CALL FnEtcCacheGet Orgs || (CALL FnEtcCacheMiss %~n0 "Organizations.csv" & GOTO CSV)
SET "Output_Data_Orgs=%Output_Cache_Orgs%"
FOR %%a IN (%Output_Data_Orgs%) DO CALL :FROMCACHE "%%a"
GOTO DONE

:FROMCACHE <OrgId>
    SET "Local_Prefix=Output_Data_Org%Output_Data_OrgsCount%"
    SET "%Local_Prefix%Id=%~1"
    CALL FnEtcCacheGet OrgIdentifier "[%~1]"
    SET "%Local_Prefix%Identifier=%Output_Cache_OrgIdentifier%"
    CALL FnEtcCacheGet OrgName "[%~1]"
    SET "%Local_Prefix%Name=%Output_Cache_OrgName%"
    CALL FnEtcCacheGet OrgDescription "[%~1]"
    SET "%Local_Prefix%Description=%Output_Cache_OrgDescription%"
    CALL FnEtcCacheGet OrgRootPath "[%~1]"
    SET "%Local_Prefix%RootPath=%Output_Cache_OrgRootPath%"
    SET /A Output_Data_OrgsCount+=1
    SET "Local_Prefix="
    EXIT /B 0

:: MAPPING(A: Id, B: Identifier, C: Name, D: Description, E: RootPath)
:CSV
SET "Local_DataPath=%~dp0..\..\..\..\Data\Organizations.csv"
FOR /F "usebackq skip=1 tokens=1-5 delims=, eol=#" %%a IN ("%Local_DataPath%") DO (
    IF DEFINED Output_Data_Orgs CALL SET "Output_Data_Orgs=%%Output_Data_Orgs%% %%a"
    IF NOT DEFINED Output_Data_Orgs SET "Output_Data_Orgs=%%a"
    CALL SET "Output_Data_Org%%Output_Data_OrgsCount%%Id=%%a"
    CALL SET "Output_Data_Org%%Output_Data_OrgsCount%%Identifier=%%b"
    CALL SET "Output_Data_Org%%Output_Data_OrgsCount%%Name=%%c"
    CALL SET "Output_Data_Org%%Output_Data_OrgsCount%%Description=%%d"
    CALL SET "Output_Data_Org%%Output_Data_OrgsCount%%RootPath=%%e"
    SET /A Output_Data_OrgsCount+=1
    IF DEFINED Local_OrgsIndexMode (
        CALL FnEtcCacheSet "OrgId[%%a]" "%%a"
        CALL FnEtcCacheSet "OrgIdentifier[%%a]" "%%b"
        CALL FnEtcCacheSet "OrgName[%%a]" "%%c"
        CALL FnEtcCacheSet "OrgDescription[%%a]" "%%d"
        CALL FnEtcCacheSet "OrgRootPath[%%a]" "%%e"
    )
)
IF DEFINED Local_OrgsIndexMode (
    CALL FnEtcCacheSet "Orgs" "%Output_Data_Orgs%"
    CALL FnEtcCacheSet "OrgsCount" "%Output_Data_OrgsCount%"
)

:DONE
SET "Local_OrgsIndexMode="
EXIT /B 0
