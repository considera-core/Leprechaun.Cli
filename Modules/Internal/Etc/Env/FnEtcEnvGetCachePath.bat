:: FnEtcEnvGetCachePath
:: -- Output:
:: --   Output_Env_CachePath                    (string) path to the cache index root (C:\.leprechaun\Leprechaun.Cli\cache)
:: -- Exit:
:: --   0 when the index exists, 1 when it has not been built yet (run Leprechaun-Index).
:: --   The path is exported either way.

@ECHO OFF

:: Same root as FnEtcCacheGet, FnEtcCacheSet, Leprechaun-Index and Leprechaun-Clean.
SET "Output_Env_CachePath=C:\.leprechaun\Leprechaun.Cli\cache"

IF NOT EXIST "%Output_Env_CachePath%" EXIT /B 1
EXIT /B 0
