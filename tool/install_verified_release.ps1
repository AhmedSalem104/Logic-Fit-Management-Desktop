$ErrorActionPreference = 'Stop'

$project = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$stable = Join-Path $project 'dist\TOP-GYM'
$stableExe = Join-Path $stable 'TOP-GYM.exe'
$release = Join-Path $project 'build\windows\x64\runner\Release'
$releaseExe = Join-Path $release 'TOP-GYM.exe'

if (!(Test-Path -LiteralPath $stableExe -PathType Leaf)) {
  throw 'The permanent application executable is missing.'
}
if (!(Test-Path -LiteralPath $releaseExe -PathType Leaf)) {
  throw 'The validated Windows Release executable is missing.'
}

$running = Get-CimInstance Win32_Process -Filter "Name = 'TOP-GYM.exe'" |
  Where-Object { $_.ExecutablePath -eq $stableExe }
if ($running) {
  throw 'The permanent application is open; close it normally before installation.'
}

$required = @(
  'TOP-GYM.exe',
  'flutter_windows.dll',
  'sqlite3.dll',
  'pdfium.dll',
  'data\app.so',
  'data\flutter_assets\AssetManifest.bin'
)
foreach ($relativePath in $required) {
  if (!(Test-Path -LiteralPath (Join-Path $release $relativePath) -PathType Leaf)) {
    throw "The release bundle is incomplete: $relativePath"
  }
}

$rollbackRoot = Join-Path $project 'dist\.rollback'
New-Item -ItemType Directory -Path $rollbackRoot -Force | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
$rollback = Join-Path $rollbackRoot "TOP-GYM-before-1.0.44_$stamp"
New-Item -ItemType Directory -Path $rollback | Out-Null
Get-ChildItem -LiteralPath $stable -Force | ForEach-Object {
  Copy-Item -LiteralPath $_.FullName -Destination $rollback -Recurse -Force
}

function Get-TreeHashes([string]$root) {
  $base = (Resolve-Path -LiteralPath $root).Path.TrimEnd('\')
  return @(
    Get-ChildItem -LiteralPath $root -File -Recurse -Force |
      ForEach-Object {
        $relativePath = $_.FullName.Substring($base.Length).TrimStart('\')
        $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $_.FullName).Hash
        "$relativePath|$($_.Length)|$hash"
      } | Sort-Object
  )
}

$originalTree = Get-TreeHashes $stable
$rollbackTree = Get-TreeHashes $rollback
if (($originalTree -join "`n") -cne ($rollbackTree -join "`n")) {
  throw 'Rollback copy verification failed; the permanent app was not changed.'
}

# Overlay only Flutter runtime artifacts. Existing settings, shortcut assets,
# reports and any unrelated files in the permanent directory are preserved.
Copy-Item -LiteralPath (Join-Path $release 'data') -Destination $stable -Recurse -Force
Get-ChildItem -LiteralPath $release -File -Force | ForEach-Object {
  Copy-Item -LiteralPath $_.FullName -Destination $stable -Force
}

$mismatches = @()
$releaseRoot = (Resolve-Path -LiteralPath $release).Path.TrimEnd('\')
foreach ($file in Get-ChildItem -LiteralPath $release -File -Recurse -Force) {
  $relativePath = $file.FullName.Substring($releaseRoot.Length).TrimStart('\')
  $installedPath = Join-Path $stable $relativePath
  if (!(Test-Path -LiteralPath $installedPath -PathType Leaf)) {
    $mismatches += "missing:$relativePath"
    continue
  }
  $sourceHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $file.FullName).Hash
  $installedHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $installedPath).Hash
  if ($sourceHash -ne $installedHash) { $mismatches += "hash:$relativePath" }
}
if ($mismatches.Count -gt 0) {
  throw "Permanent install verification failed: $($mismatches -join ', ')"
}

$exeHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $stableExe).Hash
Write-Output "INSTALL_COPY=OK"
Write-Output "EXECUTABLE_SHA256=$exeHash"
Write-Output "ROLLBACK_PATH=$rollback"
Write-Output "ROLLBACK_FILES=$($rollbackTree.Count)"
