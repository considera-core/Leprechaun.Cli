[OutputType([void])]
param()

# Removes the generated cache and build artifacts (Cache and Bin). See Leprechaun-Clean.bat.
& "$PSScriptRoot\Leprechaun-Clean.bat"
exit $LASTEXITCODE
