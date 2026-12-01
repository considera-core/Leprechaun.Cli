:: FnEtcCacheSet <Key> <Value?>
:: -- Desc:
:: --   Sets the value of a cache key in O(1). The key Name[a][b] is written to the
:: --   leaf file C:\.leprechaun\Leprechaun.Cli\cache\Name\a\b.value, creating the
:: --   directories on the way.
:: --   An empty value still writes the leaf, so a key that is known to be empty
:: --   (ex: a project with no dependencies) reads back as a hit.
:: -- Input:
:: --   <Key>                              The cache key to set (ex: SuiteName[considera][consideraweb]).
:: --   <Value?>                           The value to set for the cache key.
:: -- Output: void

@ECHO OFF
SETLOCAL EnableExtensions DisableDelayedExpansion

:: INPUT
SET "Input_Key=%~1"
SET "Input_Value=%~2"

IF NOT DEFINED Input_Key CALL FnEtcLogError %~n0 "Missing required argument <Key>" & EXIT /B 1

:: PATH: Name[a][b] -> C:\.leprechaun\Leprechaun.Cli\cache\Name\a\b.value
:: (same root as FnEtcCacheGet, FnEtcEnvGetCachePath, Leprechaun-Index and Leprechaun-Clean)
SET "Local_Rel=%Input_Key%"
SET "Local_Rel=%Local_Rel:][=\%"
SET "Local_Rel=%Local_Rel:[=\%"
SET "Local_Rel=%Local_Rel:]=%"
FOR %%I IN ("C:\.leprechaun\Leprechaun.Cli\cache\%Local_Rel%.value") DO (
    SET "Local_Leaf=%%~fI"
    SET "Local_Dir=%%~dpI"
)

IF NOT EXIST "%Local_Dir%" MKDIR "%Local_Dir%" 2>NUL
IF NOT EXIST "%Local_Dir%" CALL FnEtcLogError %~n0 "Could not create cache directory %Local_Dir%" & EXIT /B 1

:: WRITE
:: Echoed through delayed expansion so &, |, <, >, ( and ) in a value are written literally.
SETLOCAL EnableDelayedExpansion
> "!Local_Leaf!" ECHO(!Input_Value!
IF ERRORLEVEL 1 (
    ENDLOCAL
    CALL FnEtcLogError %~n0 "Could not write cache leaf %Local_Leaf%"
    EXIT /B 1
)
EXIT /B 0
