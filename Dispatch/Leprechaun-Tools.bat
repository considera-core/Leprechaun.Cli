:: Leprechaun-Tools
:: leprechaun tools <Powershell|CommandPrompt|Bash> [--include <Tool[]>] [--exclude <Tool[]>] [--dry-run]
:: -- Installs the recommended tools (Code, Choco, OpenSSL, Npm, Ng, Dotnet, Java) that are missing. See Leprechaun-Tools.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-Tools.ps1" %*
EXIT /B %ERRORLEVEL%
