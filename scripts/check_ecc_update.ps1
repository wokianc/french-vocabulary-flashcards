. (Join-Path $PSScriptRoot 'common.ps1')
try {
  if ($Global:EccIsWindows -and -not (Test-IsAdmin)) { Write-Fail 'Please run this BAT as Administrator.'; exit 1 }
  $git = Get-GitExe
  if (-not $git) { Write-Fail 'Git was not found. Run ECC_MENU.bat install first.'; exit 1 }
  $repo = $Global:EccRepoPath
  if (-not (Test-Path -LiteralPath (Join-Path $repo '.git'))) { Write-Fail 'ECC repo was not found. Run ECC_MENU.bat install first.'; exit 1 }
  $local = ((& $git -C $repo rev-parse HEAD) -join '').Trim()
  $branch = ((& $git -C $repo rev-parse --abbrev-ref HEAD) -join '').Trim()
  if ([string]::IsNullOrWhiteSpace($branch) -or $branch -eq 'HEAD') { $branch = 'main' }
  $code = Invoke-External -File $git -Arguments @('-C',$repo,'fetch','--prune','origin') -NoFail
  if ($code -ne 0) { Write-Fail 'Cannot reach GitHub to check ECC updates.'; exit 1 }
  $remote = ((& $git -C $repo rev-parse ('origin/' + $branch)) -join '').Trim()
  Write-Info ('Local: ' + (Short-Hash $local))
  Write-Info ('Remote: ' + (Short-Hash $remote))
  if ($local -eq $remote) { Write-Ok 'ECC is current.'; exit 0 }
  Write-Warn 'A newer ECC version exists. Run ECC_MENU.bat update to update/re-sync.'
  exit 2
} catch { Write-Fail $_.Exception.Message; exit 1 }
