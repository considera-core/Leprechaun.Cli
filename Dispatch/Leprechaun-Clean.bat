:: Leprechaun-Clean
:: leprechaun clean
:: -- Removes the generated cache and build artifacts:
:: --   C:\.leprechaun\Leprechaun.Cli\cache   the cache index (rebuild with Leprechaun-Index)
:: --   C:\.leprechaun\Leprechaun.Cli\bin     the generated shortcuts (rebuild with Leprechaun-Build)
:: --
:: -- Only generated shortcuts are removed from bin (through
:: -- FnExternalBootstrapShortcuts --clean), so hand written files there survive;
:: -- bin itself is removed once it is empty.
:: --
:: -- NOTE: bin is cleaned by a background cmd a moment after this script exits.
:: --       When this runs through a bin forwarder (leprechaun clean), cmd still
:: --       has to read the rest of that forwarder after the CALL returns, and
:: --       fails with "The system cannot find the path specified" if it is
:: --       already gone.
:: --
:: -- Self contained on purpose: after a clean nothing is on PATH, so this must
:: -- not depend on resolving any FnEtc* function by name.

@ECHO OFF
SETLOCAL EnableExtensions

:: <root>\Dispatch\ -> <root>
FOR %%I IN ("%~dp0..") DO SET "Local_Root=%%~fI"
:: Same install root as Leprechaun-Install, FnExternalBootstrapShortcuts and the cache functions.
SET "Local_Cache=C:\.leprechaun\Leprechaun.Cli\cache"
SET "Local_Bin=C:\.leprechaun\Leprechaun.Cli\bin"
SET "Local_Bootstrap=%Local_Root%\Modules\External\Bootstrap\FnExternalBootstrapShortcuts.bat"

:: CACHE
IF EXIST "%Local_Cache%" (
    RD /S /Q "%Local_Cache%"
    IF EXIST "%Local_Cache%" (
        ECHO LeprechaunCLI:Leprechaun-Clean[E]: Could not remove %Local_Cache%. Is a file in it open?
        EXIT /B 1
    )
    ECHO LeprechaunCLI:Leprechaun-Clean[I]: Removed the cache at %Local_Cache%
) ELSE (
    ECHO LeprechaunCLI:Leprechaun-Clean[I]: No cache at %Local_Cache%
)

:: BUILD ARTIFACTS
IF NOT EXIST "%Local_Bin%" (
    ECHO LeprechaunCLI:Leprechaun-Clean[I]: No build artifacts at %Local_Bin%
    EXIT /B 0
)
IF NOT EXIST "%Local_Bootstrap%" (
    ECHO LeprechaunCLI:Leprechaun-Clean[E]: FnExternalBootstrapShortcuts not found at %Local_Bootstrap%
    EXIT /B 1
)
START "" /B CMD /D /C PING -n 2 127.0.0.1 ^>NUL ^& CALL "%Local_Bootstrap%" --clean ^>NUL ^& RD "%Local_Bin%" 2^>NUL
ECHO LeprechaunCLI:Leprechaun-Clean[I]: Removing the generated shortcuts from %Local_Bin% as this command exits
ECHO LeprechaunCLI:Leprechaun-Clean[I]: Run .\Dispatch\Leprechaun-Build.ps1 to rebuild, then leprechaun index
EXIT /B 0
