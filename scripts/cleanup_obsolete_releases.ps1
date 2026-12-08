$ErrorActionPreference = 'Stop'

$workspace = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$distRoot = (Resolve-Path -LiteralPath (Join-Path $workspace 'dist')).Path
$stageRoot = (Resolve-Path -LiteralPath (Join-Path $workspace 'build\release-staging')).Path
$stableExe = Join-Path $distRoot 'TOP-GYM\TOP-GYM.exe'
$rollback104 = Join-Path $distRoot '.rollback\TOP-GYM-1.0.4-20261122'
$rollback103 = Join-Path $distRoot '.rollback\TOP-GYM-1.0.3-20261122'
$evidence = Join-Path $distRoot 'parity-evidence'

if (!(Test-Path -LiteralPath $stableExe)) { throw 'Stable executable is missing.' }
if ((Get-Item -LiteralPath $stableExe).VersionInfo.ProductVersion -ne '1.0.5+20261122') {
    throw 'Stable executable is not the validated 1.0.5 build.'
}
if (!(Test-Path -LiteralPath (Join-Path $rollback104 'user-data\top_gym_alpha.sqlite'))) {
    throw 'The current-data rollback copy is missing.'
}
if (!(Test-Path -LiteralPath (Join-Path $rollback103 'top-gym-alpha\backups\top_gym_alpha_pre_1.0.3_20261122.sqlite'))) {
    throw 'The unique older database backup is missing.'
}
if (!(Test-Path -LiteralPath $evidence)) { throw 'Acceptance evidence directory is missing.' }
if ((Get-Process TOP-GYM -ErrorAction SilentlyContinue | Measure-Object).Count -gt 0) {
    throw 'TOP-GYM is running; cleanup is unsafe.'
}

$relativeTargets = @(
    'dist\TOP-GYM-Alpha',
    'dist\TOP-GYM-Alpha-Parity',
    'dist\TOP-GYM-Alpha-Parity-20261121-Final',
    'dist\TOP-GYM-Alpha-Parity-20261121-Release-02',
    'dist\TOP-GYM-Alpha-Parity-20261121-Release-03',
    'dist\TOP-GYM-Alpha-Parity-20261121-Verified',
    'dist\.rollback\TOP-GYM-1.0.2-20261122',
    'build\release-staging\TOP-GYM-1.0.3-20261122',
    'build\release-staging\TOP-GYM-1.0.3-20261122-validated',
    'build\release-staging\TOP-GYM-1.0.4-20261122-validated',
    'build\release-staging\TOP-GYM-1.0.5-20261122-validated'
)

$targets = @()
foreach ($relativePath in $relativeTargets) {
    $candidate = Join-Path $workspace $relativePath
    if (!(Test-Path -LiteralPath $candidate)) { continue }

    $target = (Resolve-Path -LiteralPath $candidate).Path
    $allowedParent = $null
    foreach ($root in @($distRoot, $stageRoot)) {
        $prefix = $root + [IO.Path]::DirectorySeparatorChar
        if ($target.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)) {
            $allowedParent = $root
            break
        }
    }
    if ($null -eq $allowedParent -or $target -eq $allowedParent) {
        throw "Refusing target outside an approved release folder: $target"
    }

    $protectedFiles = Get-ChildItem -LiteralPath $target -Recurse -File |
        Where-Object { $_.Extension -in '.sqlite', '.sqlite3', '.db', '.png', '.jpg', '.jpeg', '.md', '.pdf', '.docx' }
    if ($protectedFiles) { throw "Database or unique evidence found; preserving: $target" }

    $activeProcesses = Get-CimInstance Win32_Process | Where-Object {
        $_.ExecutablePath -and $_.ExecutablePath.StartsWith(
            $target + [IO.Path]::DirectorySeparatorChar,
            [StringComparison]::OrdinalIgnoreCase
        )
    }
    if ($activeProcesses) { throw "A running process uses this release: $target" }

    $bytes = (Get-ChildItem -LiteralPath $target -Recurse -File | Measure-Object Length -Sum).Sum
    $targets += [PSCustomObject]@{ Path = $target; Bytes = [long]$bytes }
}

Write-Output 'Verified obsolete release directories:'
$targets | Format-Table -AutoSize

foreach ($target in $targets) {
    Remove-Item -LiteralPath $target.Path -Recurse -Force
}

Write-Output "Removed $($targets.Count) verified generated copies."
Write-Output 'Remaining user-facing dist directories:'
Get-ChildItem -LiteralPath $distRoot -Directory | Select-Object -ExpandProperty Name
Write-Output 'Preserved rollback directories:'
Get-ChildItem -LiteralPath (Join-Path $distRoot '.rollback') -Directory |
    Select-Object -ExpandProperty Name
