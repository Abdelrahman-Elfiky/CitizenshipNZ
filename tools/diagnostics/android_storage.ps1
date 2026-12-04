# Read-only breakdown of what CitizenshipNZ uses on a connected Android phone. Deletes and changes nothing.
# Usage (USB debugging on, phone unlocked):   .\tools\diagnostics\android_storage.ps1
param(
  [string]$Adb = 'D:\Android\Sdk\platform-tools\adb.exe',
  [string]$Package = 'nz.citizenship.citizenshipnz'
)

function Invoke-Phone([string]$cmd) { (& $Adb shell $cmd) -join "`n" }
function Format-Mb([double]$bytes) { '{0,9:N2} MB' -f ($bytes / 1MB) }

if (-not ((& $Adb devices) -match "`tdevice")) { Write-Host 'No phone found. Connect it, allow USB debugging, and run again.'; exit 1 }
$apkPath = ((Invoke-Phone "pm path $Package") -split "`n")[0] -replace '^package:', '' -replace "`r", ''
if (-not $apkPath) { Write-Host "$Package is not installed."; exit 1 }
$codeDir = $apkPath -replace '/[^/]+$', ''
$debuggable = (Invoke-Phone "dumpsys package $Package") -match 'DEBUGGABLE'
Write-Host ("Build type: " + $(if ($debuggable) { 'DEBUG' } else { 'release' }))

Write-Host "`n== Android's own totals (what Settings > Apps > Storage is built from; refreshed about daily)"
$stats = Invoke-Phone 'dumpsys diskstats'
$names = if ($stats -match '(?m)^Package Names: (\[.*\])') { $Matches[1] | ConvertFrom-Json }
$index = [array]::IndexOf(@($names), $Package)
foreach ($key in 'App Sizes', 'App Data Sizes', 'Cache Sizes') {
  if ($index -ge 0 -and $stats -match "(?m)^${key}: (\[.*\])") { Write-Host ('{0,-16}{1}' -f $key, (Format-Mb (@($Matches[1] | ConvertFrom-Json))[$index])) }
}

Write-Host "`n== Installed code (essential: the app itself)"
(Invoke-Phone "find $codeDir -type f -exec stat -c '%s %n' {} +") -split "`n" | ForEach-Object {
  if ($_ -match '^(\d+) (.+?)\r?$') { Write-Host ((Format-Mb ([double]$Matches[1])) + '  ' + $Matches[2].Replace($codeDir, '')) }
}

if (-not $debuggable) { Write-Host "`nPrivate data folders can only be listed for a debug build; use the totals above."; exit 0 }
Write-Host "`n== Private data by folder (size, number of files, folder)"
$rows = (Invoke-Phone "run-as $Package find . -type f -exec stat -c '%s %n' {} +") -split "`n" | ForEach-Object {
  if ($_ -match '^(\d+) \./(.+?)\r?$') { [pscustomobject]@{ Size = [double]$Matches[1]; Path = $Matches[2] } }
}
$rows | Group-Object { ($_.Path -split '/')[0] } | ForEach-Object {
  $sum = ($_.Group | Measure-Object Size -Sum).Sum
  [pscustomobject]@{ Sum = $sum; Line = '{0}  {1,5} files  {2}' -f (Format-Mb $sum), $_.Count, $_.Name }
} | Sort-Object Sum -Descending | ForEach-Object { Write-Host $_.Line }

Write-Host "`n== 15 largest private files"
$rows | Sort-Object Size -Descending | Select-Object -First 15 | ForEach-Object { Write-Host ((Format-Mb $_.Size) + '  ' + $_.Path) }

Write-Host @'

How to read the folders
  shared_prefs, files, databases, app_flutter\*.json   your data: keep
  files\avatar                                         your profile picture: keep
  cache, code_cache                                    temporary: Android may remove it
  app_flutter\flutter_assets (debug builds)            debug runtime copy: gone in a release build
'@
