param(
    [Parameter(Mandatory = $true)][string]$ManifestPath,
    [string]$EdgePath = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
)

$ErrorActionPreference = 'Stop'
if (-not (Test-Path -LiteralPath $EdgePath)) { throw "Microsoft Edge was not found: $EdgePath" }
$ManifestPath = (Resolve-Path -LiteralPath $ManifestPath).Path
$root = Split-Path -Parent $ManifestPath
$rasterManifestPath = Join-Path $root 'rasterize-manifest.json'
$raster = Get-Content -LiteralPath $rasterManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$cells = @($raster.cells)
$cellSize = [int]$raster.cell_size
$columns = [int]$raster.columns
$rowsPerSheet = [int]$raster.rows
$cellsPerSheet = [int]$raster.cells_per_sheet
$sheets = Join-Path $root 'sheets'
$pngRoot = Join-Path $root 'png'
$edgeProfilePath = Join-Path $root 'edge-profile'
New-Item -ItemType Directory -Force -Path $sheets, $pngRoot, $edgeProfilePath | Out-Null
Add-Type -AssemblyName System.Drawing

for ($start = 0; $start -lt $cells.Count; $start += $cellsPerSheet) {
    $sheetIndex = [int]($start / $cellsPerSheet)
    $htmlPath = Join-Path $sheets ("sheet-{0:D2}.html" -f $sheetIndex)
    $shotPath = Join-Path $sheets ("sheet-{0:D2}.png" -f $sheetIndex)
    $html = [System.Text.StringBuilder]::new()
    [void]$html.Append('<!doctype html><html><head><meta charset="utf-8"><style>html,body{margin:0;padding:0;width:2048px;height:4096px;overflow:hidden;background:#fff}*{box-sizing:border-box}.grid{width:2048px;height:4096px;display:grid;grid-template-columns:repeat(4,512px);grid-template-rows:repeat(8,512px)}img{display:block;width:512px;height:512px}</style></head><body><main class="grid">')
    $end = [Math]::Min($start + $cellsPerSheet, $cells.Count)
    for ($i = $start; $i -lt $end; $i++) {
        $svgPath = (Resolve-Path -LiteralPath $cells[$i].svg_path).Path
        $uri = ([System.Uri]::new($svgPath)).AbsoluteUri
        [void]$html.Append('<img src="')
        [void]$html.Append([System.Net.WebUtility]::HtmlEncode($uri))
        [void]$html.Append('">')
    }
    [void]$html.Append('</main></body></html>')
    [System.IO.File]::WriteAllText($htmlPath, $html.ToString(), [System.Text.UTF8Encoding]::new($false))
    if (Test-Path -LiteralPath $shotPath) { Remove-Item -LiteralPath $shotPath }
    $url = ([System.Uri]::new($htmlPath)).AbsoluteUri
    $stderrPath = Join-Path $sheets ("edge-{0:D2}.stderr.log" -f $sheetIndex)
    $stdoutPath = Join-Path $sheets ("edge-{0:D2}.stdout.log" -f $sheetIndex)
    $arguments = '--headless=new --disable-gpu --hide-scrollbars --no-first-run --no-default-browser-check --force-device-scale-factor=1 "--user-data-dir=' + $edgeProfilePath + '" --window-size=2048,4096 "--screenshot=' + $shotPath + '" "' + $url + '"'
    $edgeProcess = Start-Process -FilePath $EdgePath -ArgumentList $arguments -PassThru -Wait -WindowStyle Hidden -RedirectStandardError $stderrPath -RedirectStandardOutput $stdoutPath
    if ($edgeProcess.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $shotPath)) {
        $diagnostic = if (Test-Path -LiteralPath $stderrPath) { Get-Content -LiteralPath $stderrPath -Raw } else { '' }
        throw "Edge could not render illustration sheet $sheetIndex (exit $($edgeProcess.ExitCode)): $diagnostic"
    }
    $sheet = [System.Drawing.Bitmap]::FromFile($shotPath)
    try {
        if ($sheet.Width -ne ($columns * $cellSize) -or $sheet.Height -ne ($rowsPerSheet * $cellSize)) {
            throw "Unexpected sheet dimensions $($sheet.Width)x$($sheet.Height), expected $($columns * $cellSize)x$($rowsPerSheet * $cellSize)."
        }
        for ($i = $start; $i -lt $end; $i++) {
            $position = $i - $start
            $x = ($position % $columns) * $cellSize
            $y = [Math]::Floor($position / $columns) * $cellSize
            $rect = [System.Drawing.Rectangle]::new($x, $y, $cellSize, $cellSize)
            $crop = $sheet.Clone($rect, $sheet.PixelFormat)
            try {
                $dest = [System.IO.Path]::GetFullPath($cells[$i].asset_path)
                New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
                $crop.Save($dest, [System.Drawing.Imaging.ImageFormat]::Png)
            } finally {
                $crop.Dispose()
            }
        }
    } finally {
        $sheet.Dispose()
    }
    Write-Output ("Rendered sheet {0}/{1}; {2} artwork cells." -f ($sheetIndex + 1), [Math]::Ceiling($cells.Count / $cellsPerSheet), ($end - $start))
}

Write-Output ("Created {0} PNG illustrations at 512x512." -f $cells.Count)
