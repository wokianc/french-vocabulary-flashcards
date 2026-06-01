param(
    [string]$HostAddress = "0.0.0.0",
    [int]$Port = 8765,
    [string]$DataDir,
    [switch]$NoBrowser
)

$ErrorActionPreference = "Stop"

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..")).Path
$projectName = Split-Path $repoRoot -Leaf
$tempRoot = Join-Path (Split-Path $repoRoot -Parent) "AI Work Temp\$projectName"
$serverRoot = Join-Path $repoRoot "APP\local_web_admin_server"
$distDir = Join-Path $tempRoot ("web_frontend_dist_" + (Get-Date -Format "yyyyMMdd_HHmmss"))

New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null

Write-Host "[INFO] Building Web/Admin frontend outside APP lang..."
& powershell -NoLogo -NoProfile -ExecutionPolicy Bypass `
    -File (Join-Path $PSScriptRoot "run_frontend_temp.ps1") `
    -NpmArgs run build `
    -CopyDistTo $distDir
if ($LASTEXITCODE -ne 0) {
    throw "Temp frontend build failed with exit code $LASTEXITCODE"
}

$pythonExe = Join-Path $serverRoot ".venv\Scripts\python.exe"
if (-not (Test-Path -LiteralPath $pythonExe)) {
    $pythonExe = "python"
}

& $pythonExe -c "import uvicorn" | Out-Null
if ($LASTEXITCODE -ne 0) {
    throw "Backend dependencies are missing for $pythonExe."
}

$env:FRENCH_VOCAB_FRONTEND_DIST_DIR = $distDir
$env:FRENCH_VOCAB_SERVER_HOST = $HostAddress
$env:FRENCH_VOCAB_SERVER_PORT = [string]$Port
if ($DataDir) {
    $env:FRENCH_VOCAB_SERVER_DATA_DIR = [System.IO.Path]::GetFullPath($DataDir)
}

$localUrl = "http://127.0.0.1:$Port"
Write-Host "[INFO] Frontend dist: $distDir"
Write-Host "[INFO] Starting backend: $HostAddress`:$Port"
Write-Host "[INFO] Local URL: $localUrl"
if (-not $NoBrowser) {
    Start-Process $localUrl | Out-Null
}

Push-Location $serverRoot
try {
    & $pythonExe -m backend.app
    exit $LASTEXITCODE
}
finally {
    Pop-Location
}
