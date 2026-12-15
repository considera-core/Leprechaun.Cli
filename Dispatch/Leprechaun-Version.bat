:: Leprechaun-Version
:: leprechaun version [--offline]
:: -- Prints the Bff, Cli, Gui and Proxy release versions and whether each is available to use. See Leprechaun-Version.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-Version.ps1" %*
EXIT /B %ERRORLEVEL%
