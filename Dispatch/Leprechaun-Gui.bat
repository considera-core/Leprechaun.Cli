:: Leprechaun-Gui
:: leprechaun gui [<Browser>] [--bootstrap] [--no-open]
:: -- Bootstraps the Leprechaun organization data, starts Leprechaun.Proxy, Leprechaun.Bff and
:: -- Leprechaun.Gui if they are not already running, then opens the GUI in a new browser tab.
:: -- Browser: default, chrome, edge, firefox or brave. See Leprechaun-Gui.ps1.

@ECHO OFF
SETLOCAL EnableExtensions

powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0Leprechaun-Gui.ps1" %*
EXIT /B %ERRORLEVEL%
