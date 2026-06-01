param(
    [switch]$SkipFrontend,
    [switch]$SkipMobile
)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$WebRoot = Join-Path $Root "APP/local_web_admin_server"
$FrontendRoot = Join-Path $WebRoot "frontend"
$MobileRoot = Join-Path $Root "APP/mobile_app"
$VenvPython = Join-Path $WebRoot ".venv/Scripts/python.exe"

py -m venv (Join-Path $WebRoot ".venv")
& $VenvPython -m pip install --upgrade pip
& $VenvPython -m pip install -r (Join-Path $WebRoot "backend/requirements.txt")

if (-not $SkipFrontend) {
    if (Get-Command npm.cmd -ErrorAction SilentlyContinue) {
        Push-Location $FrontendRoot
        npm.cmd install
        Pop-Location
    } else {
        Write-Host "npm not found; skipping frontend dependency install."
    }
}

if (-not $SkipMobile) {
    if (Get-Command flutter -ErrorAction SilentlyContinue) {
        Push-Location $MobileRoot
        flutter pub get
        Pop-Location
    } else {
        Write-Host "flutter not found; skipping mobile dependency install."
    }
}

py (Join-Path $Root "scripts/check_template.py")
py (Join-Path $Root "scripts/check_app_clean.py") (Join-Path $Root "APP")
