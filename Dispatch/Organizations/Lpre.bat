:: Lpre <MODULE> <ACTION> <ARGS...> <FLAGS...>
:: -- Suite entry point for Leprechaun's lpre.
:: -- Thin shim: the entry depth is what tells FnEtcDispatch how to read the
:: -- positional prefix before MODULE. See Docs.md "Schema".

@ECHO OFF
SETLOCAL EnableExtensions

CALL FnEtcRouter lpre lpre %*
EXIT /B %ERRORLEVEL%
