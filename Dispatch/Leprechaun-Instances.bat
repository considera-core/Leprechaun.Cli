:: Leprechaun-Instances
:: leprechaun instances [--detailed] [--pick [<Number|Path>]] [--root <Path>] [--offline]
:: -- Seeks the Leprechaun instances (clones and forks) on this machine and lists them; --pick reinstalls from one so every leprechaun command routes to it. See Leprechaun-Instances.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-Instances.ps1" %*
EXIT /B %ERRORLEVEL%
