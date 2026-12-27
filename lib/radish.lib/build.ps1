$ErrorActionPreference = "Stop"
node (Join-Path $PSScriptRoot "../../scripts/build-native-images.mjs") @args
exit $LASTEXITCODE
