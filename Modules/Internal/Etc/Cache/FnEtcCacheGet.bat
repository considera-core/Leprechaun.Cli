:: FnEtcCacheGet <Name> <Selector?>
:: ^| FnEtcCacheGet <Key>
:: -- Desc:
:: --   Retrieves the value of a cache key in O(1). The cache is a file tree under
:: --   C:\.leprechaun\Leprechaun.Cli\cache built by Leprechaun-Index: the key
:: --   Name[a][b] is the leaf file cache\Name\a\b.value, whose first line is the
:: --   value. A lookup is one file read, no matter how many keys the cache holds.
:: -- Input:
:: --   <Name>                            The name of the cache section, or a whole key (ex: OrgIdentifier[considera]).
:: --   <Selector?>                       The optional series of selectors (ex: [org][suite]).
:: -- Output:
:: --   Output_Cache_<Name>               The value of the cache key (may be empty).
:: --   Output_Cache_LeafPath             The leaf file that was looked up, hit or miss.
:: -- Exit:
:: --   0 when the leaf exists (even when its value is empty), 1 when it does not.

@ECHO OFF
SETLOCAL EnableExtensions DisableDelayedExpansion

:: INPUT
SET "Local_Name=%~1"
SET "Local_Selector=%~2"

IF NOT DEFINED Local_Name CALL FnEtcLogError %~n0 "Missing required argument <Name>" & EXIT /B 1

:: A whole key passed as <Name> is split into its name and selector, so the output
:: variable is Output_Cache_<Name> either way.
FOR /F "tokens=1* delims=[" %%A IN ("%Local_Name%") DO (
    SET "Local_Name=%%A"
    IF NOT "%%B"=="" SET "Local_Selector=[%%B%Local_Selector%"
)

:: PATH: Name[a][b] -> C:\.leprechaun\Leprechaun.Cli\cache\Name\a\b.value
:: (same root as FnEtcCacheSet, FnEtcEnvGetCachePath, Leprechaun-Index and Leprechaun-Clean)
SET "Local_Rel=%Local_Name%%Local_Selector%"
SET "Local_Rel=%Local_Rel:][=\%"
SET "Local_Rel=%Local_Rel:[=\%"
SET "Local_Rel=%Local_Rel:]=%"
FOR %%I IN ("C:\.leprechaun\Leprechaun.Cli\cache\%Local_Rel%.value") DO SET "Local_Leaf=%%~fI"

:: LOOKUP
SET "Local_Value="
SET "Local_Code=1"
IF EXIST "%Local_Leaf%" (
    SET "Local_Code=0"
    SET /P "Local_Value=" < "%Local_Leaf%"
)

ENDLOCAL ^
    & SET "Output_Cache_%Local_Name%=%Local_Value%" ^
    & SET "Output_Cache_LeafPath=%Local_Leaf%" ^
    & EXIT /B %Local_Code%
