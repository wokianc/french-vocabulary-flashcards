param(
    [string]$ProjectRoot = (Split-Path -Parent $MyInvocation.MyCommand.Path)
)

$ErrorActionPreference = "Stop"

function Write-Step([string]$Message) {
    Write-Host "[STEP] $Message"
}

function Write-Info([string]$Message) {
    Write-Host "[INFO] $Message"
}

function Write-Warn([string]$Message) {
    Write-Host "[WARN] $Message"
}

function Invoke-Npm {
    param(
        [Parameter(Mandatory = $true)]
        [string[]]$Arguments
    )

    & npm.cmd @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "npm.cmd $($Arguments -join ' ') failed with exit code $LASTEXITCODE"
    }
}

$projectPath = (Resolve-Path -LiteralPath $ProjectRoot).Path
$frontendPath = Join-Path $projectPath "frontend"

if (-not (Test-Path -LiteralPath (Join-Path $frontendPath "package.json"))) {
    throw "frontend/package.json not found."
}

Get-Command npm.cmd -ErrorAction Stop | Out-Null

$localNodeModules = Join-Path $frontendPath "node_modules"
if (Test-Path -LiteralPath $localNodeModules) {
    Write-Step "Trying frontend build with local node_modules..."
    Push-Location $frontendPath
    try {
        & npm.cmd run build
        if ($LASTEXITCODE -eq 0) {
            Write-Info "Frontend build succeeded with local node_modules."
            exit 0
        }
        Write-Warn "Local frontend build failed; retrying with an isolated temp workspace."
    }
    finally {
        Pop-Location
    }
}
else {
    Write-Info "frontend/node_modules not found; using isolated temp workspace for production build."
}

$tempRoot = Join-Path ([System.IO.Path]::GetTempPath()) ("fvocab_frontend_build_" + [guid]::NewGuid().ToString("N"))
$tempFrontend = Join-Path $tempRoot "frontend"

try {
    Write-Step "Copying frontend sources to temp workspace..."
    New-Item -ItemType Directory -Path $tempFrontend -Force | Out-Null

    Get-ChildItem -LiteralPath $frontendPath -Force |
        Where-Object { $_.Name -notin @("node_modules", "dist") } |
        Copy-Item -Destination $tempFrontend -Recurse -Force

    Push-Location $tempFrontend
    try {
        Write-Step "Installing frontend dependencies in temp workspace..."
        if (Test-Path -LiteralPath "package-lock.json") {
            Invoke-Npm @("ci", "--include=optional")
        }
        else {
            Invoke-Npm @("install", "--include=optional")
        }

        Write-Step "Building frontend production assets in temp workspace..."
        Invoke-Npm @("run", "build")
    }
    finally {
        Pop-Location
    }

    $distSource = Join-Path $tempFrontend "dist"
    $distTarget = Join-Path $frontendPath "dist"
    if (-not (Test-Path -LiteralPath (Join-Path $distSource "index.html"))) {
        throw "Temp frontend build did not create dist/index.html."
    }

    if (Test-Path -LiteralPath $distTarget) {
        Remove-Item -LiteralPath $distTarget -Recurse -Force
    }
    Copy-Item -LiteralPath $distSource -Destination $distTarget -Recurse -Force
    Write-Info "Frontend production assets copied to frontend/dist."
}
finally {
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
