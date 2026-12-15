:: Leprechaun-Integrity
:: leprechaun integrity [--fix] [--update]
:: -- Checks the Leprechaun repos are in place, clean and up to date; --fix moves or clones them, --update pulls. See Leprechaun-Integrity.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-Integrity.ps1" %*
EXIT /B %ERRORLEVEL%
