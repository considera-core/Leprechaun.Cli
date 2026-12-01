[OutputType([void])]
param()

# Rebuilds the cache index (Cache\Index) from the CSVs under Data. See Leprechaun-Index.bat.
& "$PSScriptRoot\Leprechaun-Index.bat"
exit $LASTEXITCODE
