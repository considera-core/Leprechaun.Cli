:: Leprechaun-Instances
:: leprechaun instances [view ^| active ^| pick [^<N^|P^|I^>] ^| upgrade [^<N^|P^|I^>]] [--detailed] [--root <Path>] [--offline]
:: -- Seeks the Leprechaun instances (clones and forks) on this machine and lists them (view, the default, or active); pick reinstalls from one so every leprechaun command routes to it; upgrade merges the base into a fork's checked out branch, uncommitted. See Leprechaun-Instances.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-Instances.ps1" %*
EXIT /B %ERRORLEVEL%
