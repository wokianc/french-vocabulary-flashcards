$ErrorActionPreference = 'Stop'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
$root = Split-Path -Parent $PSScriptRoot
Push-Location $root
try {
  python scripts/check_app_clean.py APP
  exit $LASTEXITCODE
} finally {
  Pop-Location
}
