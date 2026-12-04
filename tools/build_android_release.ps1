# Android release build with the size-reducing flags from docs/PERFORMANCE.md.
# Keep a copy of build/symbols for every version you publish: it is needed to read that version's crash traces.
#   .\tools\build_android_release.ps1            # app bundle (Play Store)
#   .\tools\build_android_release.ps1 -Apk       # arm64 APK for a phone
param([switch]$Apk)

Set-Location (Split-Path $PSScriptRoot -Parent)
$flags = @('--release', '--obfuscate', '--split-debug-info=build/symbols')
if ($Apk) {
    flutter build apk @flags --target-platform android-arm64
} else {
    flutter build appbundle @flags
}
exit $LASTEXITCODE
