$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location -LiteralPath $root
$timer = [Diagnostics.Stopwatch]::StartNew()
$source = Join-Path $root 'build\windows\x64\runner\Release'
$target = Join-Path $root 'dist\TOP-GYM'
$evidence = Join-Path $root 'dist\.evidence\store-ui-20261126'
$version = '1.0.37+20261126'
$exe = Join-Path $source 'TOP-GYM.exe'
if (Get-Process TOP-GYM -ErrorAction SilentlyContinue) { throw 'Application is open; close it normally before installation.' }
if ((Get-Item -LiteralPath $exe).VersionInfo.ProductVersion -ne $version) { throw 'Unexpected release version' }
$build = Get-Content -LiteralPath (Join-Path $evidence 'windows-release-time.json') -Raw | ConvertFrom-Json
if ($build.exitCode -ne 0) { throw 'Release build did not pass' }
foreach ($required in @('TOP-GYM.exe','flutter_windows.dll','sqlite3.dll','printing_plugin.dll','pdfium.dll','data\app.so','data\icudtl.dat','data\flutter_assets\AssetManifest.bin')) {
    if (-not (Test-Path -LiteralPath (Join-Path $source $required))) { throw "Missing runtime: $required" }
}
foreach ($check in @('analyze-time.json','test-time.json')) { $gate = Get-Content -LiteralPath (Join-Path $evidence $check) -Raw | ConvertFrom-Json; if ($gate.exitCode -ne 0) { throw ('Verification failed: ' + $check) } }
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$db = Join-Path $env:TEMP 'top-gym-alpha\top_gym_alpha.sqlite'
$backup = Join-Path $env:TEMP "top-gym-alpha\backups\pre-store-ui-1.0.37-$stamp.sqlite"
& python scripts/verify_release_data.py backup $db $backup (Join-Path $evidence 'pre-install-database.json')
if ($LASTEXITCODE -ne 0) { throw 'Database backup verification failed' }
$base = Get-Content -LiteralPath (Join-Path $evidence 'pre-install-database.json') -Raw | ConvertFrom-Json
if ($base.schema_version -ne 9) { throw 'Expected schema 9; UI update must not migrate data' }
$rollback = Join-Path $root "dist\.rollback\TOP-GYM-before-$stamp"
New-Item -ItemType Directory -Path $rollback | Out-Null
Get-ChildItem -LiteralPath $target -Force | Copy-Item -Destination $rollback -Recurse -Force
$oldRuntime = @(Get-ChildItem -LiteralPath $target -Recurse -File | ForEach-Object {
    $relative = $_.FullName.Substring($target.Length + 1)
    $hash = (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash
    if ((Get-FileHash -LiteralPath (Join-Path $rollback $relative) -Algorithm SHA256).Hash -ne $hash) { throw "Rollback mismatch: $relative" }
    @{path=$relative;sha256=$hash}
})
$oldRuntime | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath (Join-Path $evidence 'rollback-runtime-hashes.json') -Encoding UTF8
if (Get-Process TOP-GYM -ErrorAction SilentlyContinue) { throw 'Application was reopened; installation stopped safely.' }
$runtime = @(Get-ChildItem -LiteralPath $source -Recurse -File | ForEach-Object {
    @{path=$_.FullName.Substring($source.Length+1);sha256=(Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash}
})
try {
    Get-ChildItem -LiteralPath $source -Force | Copy-Item -Destination $target -Recurse -Force
    foreach ($item in $runtime) {
        if ((Get-FileHash -LiteralPath (Join-Path $target $item.path) -Algorithm SHA256).Hash -ne $item.sha256) { throw "Installed hash mismatch: $($item.path)" }
    }
} catch {
    if (Get-Process TOP-GYM -ErrorAction SilentlyContinue) { throw 'Copy verification failed and application reopened; preserve work and request a normal close before rollback.' }
    Get-ChildItem -LiteralPath $rollback -Force | Copy-Item -Destination $target -Recurse -Force
    foreach ($item in $oldRuntime) {
        if ((Get-FileHash -LiteralPath (Join-Path $target $item.path) -Algorithm SHA256).Hash -ne $item.sha256) { throw ('Rollback verification failed: '+$item.path) }
    }
    throw 'Installation failed; previous runtime restored and verified. Real SQLite was not restored or reset.'
}
$timer.Stop()
$manifest = [ordered]@{
    version=$version;installedAt=(Get-Date).ToString('o');executable=(Join-Path $target 'TOP-GYM.exe');
    database=$db;databaseBackup=$backup;databaseBackupSha256=(Get-FileHash -LiteralPath $backup -Algorithm SHA256).Hash;
    rollback=$rollback;schemaBefore=9;schemaAfterExpected=9;runtime=$runtime;
    checks=@{analysis='PASS';flutterTestsPassed=25;optionalSkipped=1;widgetAcceptance='PASS: 9 screens, 9 reports, 10 editor types, AR/EN, 4 widths';releaseBuild='PASS';runtimeHashes='PASS';installedStartup='PENDING';databaseAfter='PENDING'};
    buildSeconds=$build.seconds;installPreparationAndCopySeconds=$timer.Elapsed.TotalSeconds;
    cloudEnabled=$false;realTestDataCreated=$false
}
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $target 'release-manifest.json') -Encoding UTF8
$manifest | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath (Join-Path $evidence 'install-manifest.json') -Encoding UTF8
@{version=$version;databaseBackup=$backup;rollback=$rollback;runtimeFiles=$runtime.Count;copySeconds=$timer.Elapsed.TotalSeconds;verification='STARTUP_PENDING'} | ConvertTo-Json
