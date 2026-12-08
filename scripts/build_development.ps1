param(
    [ValidateSet('windows', 'web')]
    [string]$Target = 'windows'
)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$configPath = Join-Path $projectRoot 'config\supabase.development.json'
$productionConfigPath = Join-Path $projectRoot 'config\supabase.local.json'
$supabaseProjectConfigPath = Join-Path $projectRoot 'supabase\config.toml'

if (-not (Test-Path -LiteralPath $configPath -PathType Leaf)) {
    throw 'Development Supabase config is missing. Create config/supabase.development.json locally from the example; do not use the Production config.'
}

$config = Get-Content -LiteralPath $configPath -Raw | ConvertFrom-Json
$url = [string]$config.SUPABASE_URL
$key = [string]$config.SUPABASE_PUBLISHABLE_KEY
$uri = $null
if ($config.SUPABASE_ENVIRONMENT -ne 'development') {
    throw 'Refusing to build: SUPABASE_ENVIRONMENT must be development.'
}
if (-not [Uri]::TryCreate($url, [UriKind]::Absolute, [ref]$uri) -or
    $uri.Scheme -ne 'https' -or -not $uri.Host.EndsWith('.supabase.co')) {
    throw 'Refusing to build: SUPABASE_URL must be an HTTPS hosted Supabase project URL.'
}
if (-not $key.StartsWith('sb_publishable_') -or $key.Length -le 15) {
    throw 'Refusing to build: use the Development publishable key, never a secret/service-role key.'
}

if (Test-Path -LiteralPath $supabaseProjectConfigPath -PathType Leaf) {
    $projectConfigText = Get-Content -LiteralPath $supabaseProjectConfigPath -Raw
    if ($projectConfigText -match '(?m)^\s*project_id\s*=\s*"([^"]+)"') {
        $productionHost = "$($Matches[1]).supabase.co"
        if ($uri.Host -eq $productionHost) {
            throw 'Refusing to build: URL matches the project reference configured for the Production branch.'
        }
    }
}

if (Test-Path -LiteralPath $productionConfigPath -PathType Leaf) {
    $productionConfig = Get-Content -LiteralPath $productionConfigPath -Raw | ConvertFrom-Json
    $productionUri = $null
    if ([Uri]::TryCreate([string]$productionConfig.SUPABASE_URL, [UriKind]::Absolute, [ref]$productionUri) -and
        $uri.Host -eq $productionUri.Host) {
        throw 'Refusing to build: the configured host matches the project marked Production in config/supabase.local.json.'
    }
}

Push-Location $projectRoot
try {
    if ($Target -eq 'windows') {
        & flutter build windows --release "--dart-define-from-file=$configPath"
    } else {
        & flutter build web --release "--dart-define-from-file=$configPath"
    }
    if ($LASTEXITCODE -ne 0) {
        throw "Flutter $Target Development build failed with exit code $LASTEXITCODE."
    }
} finally {
    Pop-Location
}
