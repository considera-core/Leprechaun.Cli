:: FnEtcCacheMiss <Function> <Source>
:: -- Desc:
:: --   Warns that a data reader missed the cache index and is falling back to its CSV.
:: --   Call it straight after the FnEtcCacheGet that missed: the leaf path it names is
:: --   read from Output_Cache_LeafPath.
:: -- Input:
:: --   <Function>                         The data reader that missed (ex: FnEtcDataSuites).
:: --   <Source>                           What it reads instead (ex: Suites.csv).
:: -- Output: void

@ECHO OFF
SETLOCAL EnableExtensions DisableDelayedExpansion

SET "Input_Function=%~1"
SET "Input_Source=%~2"

CALL FnEtcEnvGetCachePath
IF ERRORLEVEL 1 (
    SET "Local_Reason=no index yet"
) ELSE (
    SET "Local_Reason=index is stale"
)

CALL FnEtcLogWarning "%Input_Function%" "An index is necessary at path: %Output_Cache_LeafPath% (%Local_Reason%, run 'leprechaun index'). Reading %Input_Source% instead."
EXIT /B 0
