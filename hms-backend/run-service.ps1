[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('Eureka-server', 'GatewayMS', 'UserMs', 'ProfileMS', 'AppointmentMS', 'PharmacyMS', 'AI-Service', 'HealthPackageMS')]
    [string]$Module
)

$ErrorActionPreference = 'Stop'
$repoRoot = $PSScriptRoot
$envFile = Join-Path $repoRoot '.env'

if (-not (Test-Path -LiteralPath $envFile -PathType Leaf)) {
    throw "Missing .env file at $envFile. Create it from the supplied template and fill required values."
}

# Read simple KEY=VALUE lines into this PowerShell process. Blank lines and comments are ignored.
foreach ($line in Get-Content -LiteralPath $envFile) {
    $trimmedLine = $line.Trim()
    if (-not $trimmedLine -or $trimmedLine.StartsWith('#')) {
        continue
    }

    $separator = $trimmedLine.IndexOf('=')
    if ($separator -lt 1) {
        throw "Invalid .env line. Expected KEY=VALUE."
    }

    $name = $trimmedLine.Substring(0, $separator).Trim()
    $value = $trimmedLine.Substring($separator + 1).Trim()
    if ($name -notmatch '^[A-Za-z_][A-Za-z0-9_]*$') {
        throw "Invalid environment variable name in .env: $name"
    }

    if ($value.Length -ge 2 -and (($value.StartsWith('"') -and $value.EndsWith('"')) -or ($value.StartsWith("'") -and $value.EndsWith("'")))) {
        $value = $value.Substring(1, $value.Length - 2)
    }

    [Environment]::SetEnvironmentVariable($name, $value, 'Process')
}

$requiredByModule = @{
    'Eureka-server' = @()
    'GatewayMS' = @('JWT_SECRET')
    'UserMs' = @('DB_USERNAME', 'DB_PASSWORD', 'JWT_SECRET', 'MAIL_USERNAME', 'MAIL_PASSWORD')
    'ProfileMS' = @('DB_USERNAME', 'DB_PASSWORD', 'JWT_SECRET')
    'AppointmentMS' = @('DB_USERNAME', 'DB_PASSWORD', 'S3_BUCKET_NAME', 'S3_REGION', 'AWS_ACCESS_KEY', 'AWS_SECRET_KEY', 'TWILIO_ACCOUNT_SID', 'TWILIO_AUTH_TOKEN')
    'PharmacyMS' = @('DB_USERNAME', 'DB_PASSWORD')
    'AI-Service' = @('GEMINI_API_KEY', 'GROQ_API_KEY', 'OPENROUTER_API_KEY', 'QDRANT_HOST', 'QDRANT_API_KEY')
    'HealthPackageMS' = @('DB_USERNAME', 'DB_PASSWORD', 'JWT_SECRET')
}

$missing = @(
    foreach ($key in $requiredByModule[$Module]) {
        $value = [Environment]::GetEnvironmentVariable($key, 'Process')
        if ([string]::IsNullOrWhiteSpace($value) -or $value -match '^<.*>$') {
            $key
        }
    }
)

if ($missing.Count -gt 0) {
    throw "Set these required values in .env before starting $Module`: $($missing -join ', ')"
}

$modulePath = Join-Path $repoRoot $Module
$wrapper = Join-Path $modulePath 'mvnw.cmd'
if (-not (Test-Path -LiteralPath $wrapper -PathType Leaf)) {
    throw "Maven Wrapper not found for module $Module at $wrapper"
}

Push-Location $modulePath
try {
    Write-Host "Starting $Module. Keep this terminal open; press Ctrl+C to stop it."
    & $wrapper 'spring-boot:run'
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }
}
finally {
    Pop-Location
}
