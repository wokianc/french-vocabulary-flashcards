param(
  [string]$ProjectRoot,
  [switch]$JsonOnly,
  [switch]$NoWrite
)
. (Join-Path $PSScriptRoot 'common.ps1')
try {
  if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { $ProjectRoot = Split-Path -Parent $PSScriptRoot }
  $root = Normalize-RootPath $ProjectRoot
  $resolution = Resolve-EccLinkForCurrentMachine $root
  $machine = Get-ObjectProperty $resolution 'currentMachine'
  $machineKey = [string](Get-ObjectProperty $machine 'machineKey')
  if ([string]::IsNullOrWhiteSpace($machineKey)) { $machineKey = 'unknown-machine' }
  $activeFile = Join-Path $root ('.codex-ecc-current.' + $machineKey + '.json')
  if ($resolution -is [System.Collections.IDictionary]) { $resolution['activeFile'] = $activeFile }
  if (-not $NoWrite) { Write-JsonFile $resolution $activeFile }

  $status = [string](Get-ObjectProperty $resolution 'status')
  if ($JsonOnly) {
    $resolution | ConvertTo-Json -Depth 20
  } else {
    Write-Info ('Project root: ' + $root)
    Write-Info ('Machine key: ' + $machineKey)
    Write-Info ('Host: ' + (Get-ObjectProperty $machine 'hostName') + ', platform=' + (Get-ObjectProperty $machine 'platform') + ', primary MAC=' + (Get-ObjectProperty $machine 'primaryMac'))
    Write-Info ('Resolution status: ' + $status)
    if (-not $NoWrite) { Write-Ok ('Machine-specific resolution saved: ' + $activeFile) }
    $validation = Get-ObjectProperty $resolution 'validation'
    if ($validation) {
      Write-Info ('skillsRoot: ' + (Get-ObjectProperty $validation 'skillsRoot'))
      Write-Info ('skillsDetected: ' + (Get-ObjectProperty $validation 'skillsDetected'))
      Write-Info ('globalAgents: ' + (Get-ObjectProperty $validation 'globalAgents'))
      Write-Info ('eccRepo: ' + (Get-ObjectProperty $validation 'eccRepo'))
    }
  }

  if ($status -eq 'connected') { exit 0 }
  if ($status -eq 'partial') { exit 2 }
  exit 2
} catch {
  Write-Fail $_.Exception.Message
  exit 1
}
