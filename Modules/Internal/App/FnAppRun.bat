:: FnAppRun <OrgId> <SuiteId> <ProjectId> <Arg[]> <Flag[]>
:: leprechaun function app run <OrgId> <SuiteId> <ProjectId> <Arg[]>
:: -- Same as FnAppLaunch, but always launches the project dependencies first (--deps).
:: -- Flags (passed through to FnAppLaunch):
:: --   --here:               run in this window instead of spawning a new one
:: --   -v, --verbose:        verbose

@ECHO OFF
SETLOCAL EnableExtensions

:: [Function(FnAppRun)]
:: [Param(OrgId, string, required)]
:: [Param(SuiteId, string, required)]
:: [Param(ProjectId, string, required)]
:: [Param(Flags, list, optional)]
:: [Level(Project)]

:: Everything, validation included, is FnAppLaunch's. A --deps given by the caller
:: as well is harmless: FnEtcFlagsContains only checks presence.
CALL FnAppLaunch %* --deps
EXIT /B %ERRORLEVEL%
