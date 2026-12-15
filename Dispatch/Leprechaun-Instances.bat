:: Leprechaun-Instances
:: leprechaun instances [view ^| active ^| pick [^<N^|P^|I^>] ^| upgrade-from-base [^<N^|P^|I^>]] [--detailed] [--into <Branch>] [--root <Path>] [--offline]
:: -- Seeks the Leprechaun instances (clones and forks) on this machine and lists them (view, the default, or active); pick reinstalls from one so every leprechaun command routes to it; upgrade-from-base merges the base into a fork. See Leprechaun-Instances.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-Instances.ps1" %*
EXIT /B %ERRORLEVEL%
