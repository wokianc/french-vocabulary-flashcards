. (Join-Path $PSScriptRoot 'common.ps1')
try {
  if ($Global:EccIsWindows -and -not (Test-IsAdmin)) { Write-Fail 'Please run this BAT as Administrator.'; exit 1 }
  $installer = Join-Path $PSScriptRoot 'install_global_ecc_for_codex.ps1'
  if (-not (Test-Path -LiteralPath $installer)) { throw ('Missing installer script: ' + $installer) }
  Write-Info 'Updating shared Codex skills / ECC through the shared installer engine.'
  if ($Global:EccIsWindows) {
    $ps = Join-Path $PSHOME 'powershell.exe'
    if (-not (Test-Path -LiteralPath $ps)) { $ps = 'powershell.exe' }
    & $ps -NoLogo -NoProfile -ExecutionPolicy Bypass -File $installer
  } else {
    $ps = Get-ExePath 'pwsh'
    if (-not $ps) { $ps = Get-ExePath 'powershell' }
    if (-not $ps) { $ps = 'pwsh' }
    & $ps -NoLogo -NoProfile -File $installer
  }
  $code = $LASTEXITCODE
  if ($null -eq $code) { $code = 0 }
  exit $code
} catch {
  try { Write-Fail $_.Exception.Message } catch { Write-Host ('[ERROR] ' + $_.Exception.Message) }
  exit 1
}
