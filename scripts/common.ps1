$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}
try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch {}

function Test-EccIsWindows {
  try { return ([Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT) } catch { return $false }
}

$Global:EccIsWindows = Test-EccIsWindows
$Global:EccPathSeparator = [IO.Path]::PathSeparator
$Global:UserHome = [Environment]::GetFolderPath('UserProfile')
if ([string]::IsNullOrWhiteSpace($Global:UserHome)) { $Global:UserHome = $env:USERPROFILE }
if ([string]::IsNullOrWhiteSpace($Global:UserHome)) { $Global:UserHome = $env:HOME }
if ([string]::IsNullOrWhiteSpace($Global:UserHome)) { $Global:UserHome = $HOME }

function Get-PlatformName {
  if ($Global:EccIsWindows) { return 'windows' }
  try {
    if ($PSVersionTable.OS -match 'Darwin') { return 'macos' }
    if ($PSVersionTable.OS -match 'Linux') { return 'linux' }
  } catch {}
  try {
    $u = ((& uname -s) -join '').Trim()
    if ($u -match 'Darwin') { return 'macos' }
    if ($u -match 'Linux') { return 'linux' }
  } catch {}
  try { return ([Environment]::OSVersion.Platform.ToString().ToLowerInvariant()) } catch { return 'unknown' }
}

$Global:EccPlatform = Get-PlatformName

function Get-DefaultEccRepoPath {
  if (-not [string]::IsNullOrWhiteSpace($env:CODEX_ECC_REPO)) { return $env:CODEX_ECC_REPO }
  if ($Global:EccIsWindows) { return 'C:\AI\everything-claude-code' }
  return (Join-Path (Join-Path $Global:UserHome 'AI') 'everything-claude-code')
}

function Normalize-MacAddressText([string]$Mac){
  if ([string]::IsNullOrWhiteSpace($Mac)) { return '' }
  $hex = ([regex]::Replace($Mac.ToUpperInvariant(), '[^0-9A-F]', ''))
  if ($hex.Length -ne 12) { return $Mac.ToUpperInvariant() }
  $parts = @()
  for ($i = 0; $i -lt 12; $i += 2) { $parts += $hex.Substring($i, 2) }
  return ($parts -join '-')
}

function Get-CurrentHostNameForSkillsLink {
  try {
    $h = [Environment]::MachineName
    if (-not [string]::IsNullOrWhiteSpace($h)) { return $h.ToUpperInvariant() }
  } catch {}
  try {
    $h = ((& hostname) -join '').Trim()
    if (-not [string]::IsNullOrWhiteSpace($h)) { return $h.ToUpperInvariant() }
  } catch {}
  return ''
}

function Get-CurrentMacsForSkillsLink {
  $macs = @()
  try {
    $macs += @(Get-NetAdapter -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' } | ForEach-Object { [string]$_.MacAddress })
  } catch {}
  if ($macs.Count -eq 0) {
    try {
      $out = ((& getmac) -join "`n")
      $macs += @([regex]::Matches($out, '([0-9A-Fa-f]{2}[-:]){5}[0-9A-Fa-f]{2}') | ForEach-Object { $_.Value })
    } catch {}
  }
  return @($macs | ForEach-Object { Normalize-MacAddressText $_ } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Sort-Object -Unique)
}

function Resolve-SkillsRootFromProjectLink {
  try {
    $projectRoot = Split-Path -Parent $PSScriptRoot
    $linkPath = Join-Path $projectRoot '.codex-skills-link.json'
    if (-not (Test-Path -LiteralPath $linkPath)) { return '' }
    $registry = Get-Content -Raw -LiteralPath $linkPath | ConvertFrom-Json
    $machines = @($registry.machines)
    if ($machines.Count -eq 0) { return '' }
    $machineId = ''
    if (-not [string]::IsNullOrWhiteSpace($env:CODEX_MACHINE_ID)) { $machineId = $env:CODEX_MACHINE_ID.ToLowerInvariant() }
    $hostName = Get-CurrentHostNameForSkillsLink
    $macs = @(Get-CurrentMacsForSkillsLink)
    foreach ($entry in $machines) {
      $entryId = ''
      try { $entryId = ([string]$entry.id).ToLowerInvariant() } catch {}
      if (-not [string]::IsNullOrWhiteSpace($machineId) -and $entryId -eq $machineId) {
        if (-not [string]::IsNullOrWhiteSpace($entry.skills_root)) { return [string]$entry.skills_root }
      }
      $entryHosts = @()
      try { $entryHosts = @($entry.hostnames | ForEach-Object { ([string]$_).ToUpperInvariant() }) } catch {}
      if (-not [string]::IsNullOrWhiteSpace($hostName) -and $entryHosts -contains $hostName) {
        if (-not [string]::IsNullOrWhiteSpace($entry.skills_root)) { return [string]$entry.skills_root }
      }
      $entryMacs = @()
      try { $entryMacs = @($entry.mac_addresses | ForEach-Object { Normalize-MacAddressText ([string]$_) }) } catch {}
      foreach ($m in $macs) {
        if ($entryMacs -contains $m) {
          if (-not [string]::IsNullOrWhiteSpace($entry.skills_root)) { return [string]$entry.skills_root }
        }
      }
    }
  } catch {}
  return ''
}

function Get-DefaultSkillsRoot {
  if (-not [string]::IsNullOrWhiteSpace($env:CODEX_SKILLS_ROOT)) { return $env:CODEX_SKILLS_ROOT }
  if (-not [string]::IsNullOrWhiteSpace($env:CODEX_ECC_SKILLS_ROOT)) { return $env:CODEX_ECC_SKILLS_ROOT }
  $linked = Resolve-SkillsRootFromProjectLink
  if (-not [string]::IsNullOrWhiteSpace($linked)) { return $linked }
  return (Join-Path (Join-Path $Global:UserHome '.agents') 'skills')
}

$Global:EccRepoPath = Get-DefaultEccRepoPath
$Global:EccRepoUrl = 'https://github.com/affaan-m/everything-claude-code.git'
$Global:SkillsRoot = Get-DefaultSkillsRoot
$Global:CodexHome = Join-Path $Global:UserHome '.codex'
$Global:ManifestPath = Join-Path $Global:CodexHome 'ECC_GLOBAL_INSTALL_MANIFEST.json'
$Global:SkillManifestPath = Join-Path $Global:CodexHome 'ECC_SKILLS_SYNC_MANIFEST.json'

function Write-Info([string]$m){ Write-Host ('[INFO] ' + $m) -ForegroundColor Cyan }
function Write-Ok([string]$m){ Write-Host ('[OK] ' + $m) -ForegroundColor Green }
function Write-Warn([string]$m){ Write-Host ('[WARN] ' + $m) -ForegroundColor Yellow }
function Write-Fail([string]$m){ Write-Host ('[ERROR] ' + $m) -ForegroundColor Red }

function Test-IsAdmin {
  if (-not $Global:EccIsWindows) { return $false }
  try {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
  } catch { return $false }
}

function Ensure-Directory([string]$Path){
  if ([string]::IsNullOrWhiteSpace($Path)) { return }
  if (-not (Test-Path -LiteralPath $Path)) { New-Item -ItemType Directory -Force -Path $Path | Out-Null }
}

function Add-PathIfExists([string]$Path){
  if ([string]::IsNullOrWhiteSpace($Path)) { return }
  if (-not (Test-Path -LiteralPath $Path)) { return }
  $sep = [string]$Global:EccPathSeparator
  $current = ''
  if ($env:Path) { $current = [string]$env:Path }
  $parts = @()
  if (-not [string]::IsNullOrWhiteSpace($current)) { $parts = @($current -split [regex]::Escape($sep)) }
  if ($parts -notcontains $Path) { $env:Path = $Path + $sep + $current }
}

function Refresh-ToolPath {
  if ($Global:EccIsWindows) {
    if ($env:ProgramFiles) {
      Add-PathIfExists (Join-Path $env:ProgramFiles 'Git\cmd')
      Add-PathIfExists (Join-Path $env:ProgramFiles 'Git\bin')
      Add-PathIfExists (Join-Path $env:ProgramFiles 'nodejs')
    }
    if (${env:ProgramFiles(x86)}) {
      Add-PathIfExists (Join-Path ${env:ProgramFiles(x86)} 'Git\cmd')
      Add-PathIfExists (Join-Path ${env:ProgramFiles(x86)} 'Git\bin')
    }
    if ($env:APPDATA) { Add-PathIfExists (Join-Path $env:APPDATA 'npm') }
    if ($env:LOCALAPPDATA) { Add-PathIfExists (Join-Path $env:LOCALAPPDATA 'Microsoft\WindowsApps') }
  } else {
    Add-PathIfExists '/opt/homebrew/bin'
    Add-PathIfExists '/usr/local/bin'
    Add-PathIfExists '/usr/bin'
  }
}

function Get-ExePath([string]$Name){
  Refresh-ToolPath
  $cmd = Get-Command $Name -ErrorAction SilentlyContinue
  if ($cmd) { return $cmd.Source }
  return $null
}

function Get-GitExe {
  $p = Get-ExePath 'git'
  if ($p) { return $p }
  if ($Global:EccIsWindows) {
    $p = Get-ExePath 'git.exe'
    if ($p) { return $p }
    $candidates = @()
    if ($env:ProgramFiles) {
      $candidates += (Join-Path $env:ProgramFiles 'Git\cmd\git.exe')
      $candidates += (Join-Path $env:ProgramFiles 'Git\bin\git.exe')
    }
    if (${env:ProgramFiles(x86)}) {
      $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Git\cmd\git.exe')
      $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Git\bin\git.exe')
    }
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { return $c } }
  }
  return $null
}

function Get-BashExe {
  $p = Get-ExePath 'bash'
  if ($p) { return $p }
  if ($Global:EccIsWindows) {
    $p = Get-ExePath 'bash.exe'
    if ($p) { return $p }
    $candidates = @()
    if ($env:ProgramFiles) {
      $candidates += (Join-Path $env:ProgramFiles 'Git\bin\bash.exe')
      $candidates += (Join-Path $env:ProgramFiles 'Git\usr\bin\bash.exe')
    }
    if (${env:ProgramFiles(x86)}) {
      $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Git\bin\bash.exe')
      $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Git\usr\bin\bash.exe')
    }
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { return $c } }
  }
  return $null
}

function Get-NpmCmd {
  if ($Global:EccIsWindows) {
    $p = Get-ExePath 'npm.cmd'
    if ($p) { return $p }
    $candidate = $null
    if ($env:ProgramFiles) { $candidate = Join-Path $env:ProgramFiles 'nodejs\npm.cmd' }
    if ($candidate -and (Test-Path -LiteralPath $candidate)) { return $candidate }
  }
  $p = Get-ExePath 'npm'
  if ($p) { return $p }
  return $null
}

function Get-CodexCli {
  if ($Global:EccIsWindows) {
    $p = Get-ExePath 'codex.cmd'
    if ($p) { return $p }
    $p = Get-ExePath 'codex.exe'
    if ($p) { return $p }
  }
  $p = Get-ExePath 'codex'
  if ($p) { return $p }
  return $null
}

function Invoke-External {
  param(
    [Parameter(Mandatory=$true)][string]$File,
    [string[]]$Arguments = @(),
    [string]$WorkingDirectory = '',
    [switch]$NoFail
  )
  $display = $File + ' ' + ($Arguments -join ' ')
  Write-Info $display
  $old = Get-Location
  try {
    if (-not [string]::IsNullOrWhiteSpace($WorkingDirectory)) { Set-Location -LiteralPath $WorkingDirectory }
    & $File @Arguments
    $code = $LASTEXITCODE
    if ($null -eq $code) { $code = 0 }
  } finally {
    Set-Location -LiteralPath $old
  }
  if (($code -ne 0) -and (-not $NoFail)) { throw ('Command failed, exit code ' + $code + ': ' + $display) }
  return $code
}

function Normalize-RootPath([string]$Path){
  return (Resolve-Path -LiteralPath $Path).Path.TrimEnd([char[]]@([char]92,[char]47))
}


function Join-RelativePath([string]$Root, [string]$Relative){
  $parts = @($Relative -split '[\\/]+' | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
  $p = $Root
  foreach ($part in $parts) { $p = Join-Path $p $part }
  return $p
}

function Get-FileHashText([string]$Path){
  if (-not (Test-Path -LiteralPath $Path)) { return '' }
  try { return (Get-FileHash -Algorithm SHA256 -LiteralPath $Path).Hash.ToLowerInvariant() } catch { return '' }
}

function Get-Sha256Short([string]$Text){
  if ($null -eq $Text) { $Text = '' }
  $sha = [Security.Cryptography.SHA256]::Create()
  $bytes = [Text.Encoding]::UTF8.GetBytes($Text)
  $hash = $sha.ComputeHash($bytes)
  return ([BitConverter]::ToString($hash)).Replace('-','').ToLowerInvariant().Substring(0,16)
}

function Get-DirectoryHash([string]$Path){
  if (-not (Test-Path -LiteralPath $Path)) { return '' }
  $root = (Resolve-Path -LiteralPath $Path).Path.TrimEnd([char[]]@([char]92,[char]47))
  $sha = [Security.Cryptography.SHA256]::Create()
  $files = @(Get-ChildItem -LiteralPath $root -Recurse -File -ErrorAction SilentlyContinue | Sort-Object FullName)
  foreach ($f in $files) {
    $rel = $f.FullName.Substring($root.Length).TrimStart([char[]]@([char]92,[char]47)).ToLowerInvariant()
    $nameBytes = [Text.Encoding]::UTF8.GetBytes($rel)
    [void]$sha.TransformBlock($nameBytes,0,$nameBytes.Length,$nameBytes,0)
    $content = [IO.File]::ReadAllBytes($f.FullName)
    [void]$sha.TransformBlock($content,0,$content.Length,$content,0)
  }
  $empty = New-Object byte[] 0
  [void]$sha.TransformFinalBlock($empty,0,0)
  return ([BitConverter]::ToString($sha.Hash)).Replace('-','').ToLowerInvariant()
}

function Read-JsonSafe([string]$Path){
  if (-not (Test-Path -LiteralPath $Path)) { return $null }
  try { return (Get-Content -Raw -LiteralPath $Path | ConvertFrom-Json) } catch { return $null }
}

function Write-JsonFile($Object, [string]$Path){
  Ensure-Directory (Split-Path -Parent $Path)
  $json = ($Object | ConvertTo-Json -Depth 20)
  $tmp = $Path + '.tmp.' + ([Guid]::NewGuid().ToString('N'))
  try {
    $json | Set-Content -LiteralPath $tmp -Encoding UTF8
    Move-Item -LiteralPath $tmp -Destination $Path -Force
  } finally {
    if (Test-Path -LiteralPath $tmp) { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
  }
}

function Acquire-EccRegistryLock([string]$ProjectRoot){
  $lockDir = Join-Path $ProjectRoot '.codex-ecc-link.lock'
  for ($i = 0; $i -lt 80; $i++) {
    try {
      if (Test-Path -LiteralPath $lockDir) {
        try {
          $age = (Get-Date) - (Get-Item -LiteralPath $lockDir).LastWriteTime
          if ($age.TotalMinutes -gt 10) {
            Write-Warn ('Removing stale ECC registry lock: ' + $lockDir)
            Remove-Item -LiteralPath $lockDir -Recurse -Force -ErrorAction SilentlyContinue
          }
        } catch {}
      }
      New-Item -ItemType Directory -Path $lockDir -ErrorAction Stop | Out-Null
      try { $ownerIdentity = Get-CurrentMachineIdentity; $ownerKey = [string]$ownerIdentity['machineKey']; Set-Content -LiteralPath (Join-Path $lockDir 'owner.txt') -Encoding UTF8 -Value ((Get-Date).ToString('yyyy-MM-dd HH:mm:ss') + ' ' + $ownerKey) } catch {}
      return $lockDir
    } catch {
      Start-Sleep -Milliseconds (100 + (Get-Random -Minimum 0 -Maximum 150))
    }
  }
  throw ('Could not acquire ECC registry lock: ' + $lockDir)
}

function Release-EccRegistryLock([string]$LockDir){
  if (-not [string]::IsNullOrWhiteSpace($LockDir) -and (Test-Path -LiteralPath $LockDir)) {
    Remove-Item -LiteralPath $LockDir -Recurse -Force -ErrorAction SilentlyContinue
  }
}

function Count-SkillFolders([string]$Root){
  if (-not (Test-Path -LiteralPath $Root)) { return 0 }
  return @(
    Get-ChildItem -LiteralPath $Root -Recurse -Filter 'SKILL.md' -File -ErrorAction SilentlyContinue
  ).Count
}

function Get-SkillNames([string]$Root, [int]$Limit){
  if (-not (Test-Path -LiteralPath $Root)) { return @() }
  $rootFull = (Resolve-Path -LiteralPath $Root).Path
  $items = @(Get-ChildItem -LiteralPath $Root -Recurse -Filter 'SKILL.md' -File -ErrorAction SilentlyContinue |
    ForEach-Object {
      $dir = Split-Path -Parent $_.FullName
      $rel = $dir.Substring($rootFull.Length).TrimStart('\','/')
      if ([string]::IsNullOrWhiteSpace($rel)) { Split-Path -Leaf $dir } else { $rel -replace '\\','/' }
    } |
    Sort-Object)
  if ($Limit -gt 0) { $items = @($items | Select-Object -First $Limit) }
  return @($items)
}

function Short-Hash([string]$Text){
  if ([string]::IsNullOrWhiteSpace($Text)) { return '' }
  if ($Text.Length -le 10) { return $Text }
  return $Text.Substring(0,10)
}

function Update-MarkedBlock {
  param(
    [Parameter(Mandatory=$true)][string]$Path,
    [Parameter(Mandatory=$true)][string]$Begin,
    [Parameter(Mandatory=$true)][string]$End,
    [object]$BlockLines = @()
  )
  Ensure-Directory (Split-Path -Parent $Path)
  $existing = ''
  if (Test-Path -LiteralPath $Path) {
    $existing = Get-Content -Raw -LiteralPath $Path
    if ($null -eq $existing) { $existing = '' }
  }
  if ($null -eq $BlockLines) { $BlockLines = @() }
  if ($BlockLines -is [string]) {
    $normalizedBlockLines = @($BlockLines)
  } else {
    $normalizedBlockLines = @($BlockLines | ForEach-Object { if ($null -eq $_) { '' } else { [string]$_ } })
  }
  $block = @($Begin) + $normalizedBlockLines + @($End)
  $blockText = ($block -join [Environment]::NewLine)
  $pattern = [regex]::Escape($Begin) + '(?s).*?' + [regex]::Escape($End)
  if ([regex]::IsMatch($existing, $pattern)) {
    $newText = [regex]::Replace($existing, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $blockText })
  } else {
    if ([string]::IsNullOrWhiteSpace($existing)) { $newText = $blockText + [Environment]::NewLine }
    else { $newText = $existing.TrimEnd() + [Environment]::NewLine + [Environment]::NewLine + $blockText + [Environment]::NewLine }
  }
  Set-Content -LiteralPath $Path -Encoding UTF8 -Value $newText
}

function Backup-Directory([string]$Source, [string]$BackupRoot){
  if (-not (Test-Path -LiteralPath $Source)) { return $null }
  Ensure-Directory $BackupRoot
  $name = Split-Path -Leaf $Source
  $dst = Join-Path $BackupRoot $name
  if (Test-Path -LiteralPath $dst) { Remove-Item -LiteralPath $dst -Recurse -Force }
  Copy-Item -LiteralPath $Source -Destination $dst -Recurse -Force
  return $dst
}

function Replace-Directory([string]$Source, [string]$Destination){
  if (Test-Path -LiteralPath $Destination) { Remove-Item -LiteralPath $Destination -Recurse -Force }
  Copy-Item -LiteralPath $Source -Destination $Destination -Recurse -Force
}

function Get-EccSkillSources([string]$Repo){
  $map = @{}
  $full = Join-Path $Repo 'skills'
  if (Test-Path -LiteralPath $full) {
    Get-ChildItem -LiteralPath $full -Directory -ErrorAction SilentlyContinue | ForEach-Object {
      if (Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md')) {
        $map[$_.Name] = [ordered]@{ path=$_.FullName; source='full' }
      }
    }
  }
  $overlay = Join-Path (Join-Path $Repo '.agents') 'skills'
  if (Test-Path -LiteralPath $overlay) {
    Get-ChildItem -LiteralPath $overlay -Directory -ErrorAction SilentlyContinue | ForEach-Object {
      if (Test-Path -LiteralPath (Join-Path $_.FullName 'SKILL.md')) {
        $map[$_.Name] = [ordered]@{ path=$_.FullName; source='codex-overlay' }
      }
    }
  }
  return $map
}

function Get-ObjectProperty($Object, [string]$Name){
  if ($null -eq $Object) { return $null }
  if ($Object -is [System.Collections.IDictionary]) {
    if ($Object.Contains($Name)) { return $Object[$Name] }
    return $null
  }
  try {
    $p = $Object.PSObject.Properties[$Name]
    if ($p) { return $p.Value }
  } catch {}
  return $null
}

function ConvertTo-Array($Value){
  if ($null -eq $Value) { return @() }
  if ($Value -is [System.Array]) { return @($Value) }
  return @($Value)
}

function ConvertTo-StringArray($Value){
  $out = @()
  foreach ($v in (ConvertTo-Array $Value)) {
    if ($null -ne $v -and -not [string]::IsNullOrWhiteSpace([string]$v)) { $out += [string]$v }
  }
  return @($out)
}

function Get-MachineMacAddresses {
  $items = @()
  try {
    $interfaces = [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()
    foreach ($ni in $interfaces) {
      $type = $ni.NetworkInterfaceType.ToString()
      if ($type -eq 'Loopback' -or $type -eq 'Tunnel') { continue }
      $raw = $ni.GetPhysicalAddress().ToString()
      if ([string]::IsNullOrWhiteSpace($raw) -or $raw.Length -lt 12) { continue }
      $formatted = ($raw.ToUpperInvariant() -replace '(.{2})(?=.)','$1-')
      $statusRank = 1
      try { if ($ni.OperationalStatus.ToString() -eq 'Up') { $statusRank = 0 } } catch {}
      $typeRank = 1
      if ($type -eq 'Ethernet' -or $type -eq 'Wireless80211') { $typeRank = 0 }
      $items += [pscustomobject]@{ mac=$formatted; statusRank=$statusRank; typeRank=$typeRank; name=$ni.Name }
    }
  } catch {}
  $macs = @($items | Sort-Object statusRank,typeRank,mac | ForEach-Object { $_.mac } | Sort-Object -Unique)
  return @($macs)
}

function Get-CurrentMachineIdentity {
  $hostName = ''
  try { $hostName = [System.Net.Dns]::GetHostName() } catch {}
  if ([string]::IsNullOrWhiteSpace($hostName)) { $hostName = $env:COMPUTERNAME }
  if ([string]::IsNullOrWhiteSpace($hostName)) { try { $hostName = ((& hostname) -join '').Trim() } catch {} }
  $userName = ''
  try { $userName = [Environment]::UserName } catch {}
  $macs = @(Get-MachineMacAddresses)
  $primaryMac = ''
  if ($macs.Count -gt 0) { $primaryMac = [string]$macs[0] }
  $keySource = ($hostName + '|' + $userName + '|' + $Global:EccPlatform + '|' + $primaryMac)
  if ([string]::IsNullOrWhiteSpace($primaryMac)) { $keySource = ($hostName + '|' + $userName + '|' + $Global:EccPlatform) }
  $machineKey = 'machine-' + (Get-Sha256Short $keySource)
  return [ordered]@{
    machineKey = $machineKey
    hostName = $hostName
    userName = $userName
    platform = $Global:EccPlatform
    primaryMac = $primaryMac
    macAddresses = @($macs)
  }
}

function Get-EccLinkPath([string]$ProjectRoot){
  return (Join-Path $ProjectRoot '.codex-ecc-link.json')
}

function Read-EccLinkRegistry([string]$ProjectRoot){
  $path = Get-EccLinkPath $ProjectRoot
  $existing = Read-JsonSafe $path
  if ($existing) {
    $schema = [string](Get-ObjectProperty $existing 'schema')
    if ($schema -eq 'codex-ecc-machine-registry-v1') {
      try { $existing | Add-Member -NotePropertyName 'linkFile' -NotePropertyValue $path -Force } catch {}
      return $existing
    }
  }
  $registry = [ordered]@{
    schema = 'codex-ecc-machine-registry-v1'
    updatedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    linkFile = $path
    latestLinkedMachineKey = ''
    machines = @()
  }
  if ($existing) { $registry['legacyLastSingleMachineLink'] = $existing }
  return $registry
}

function Get-EntryMacAddresses($Entry){
  $machine = Get-ObjectProperty $Entry 'machine'
  $macs = @(ConvertTo-StringArray (Get-ObjectProperty $machine 'macAddresses'))
  $primary = [string](Get-ObjectProperty $machine 'primaryMac')
  if (-not [string]::IsNullOrWhiteSpace($primary) -and ($macs -notcontains $primary)) { $macs += $primary }
  return @($macs | Sort-Object -Unique)
}

function Test-MachineEntryMatchesIdentity($Entry, $Identity){
  $machine = Get-ObjectProperty $Entry 'machine'
  $entryKey = [string](Get-ObjectProperty $machine 'machineKey')
  $identityKey = [string](Get-ObjectProperty $Identity 'machineKey')
  if (-not [string]::IsNullOrWhiteSpace($entryKey) -and $entryKey -eq $identityKey) { return $true }
  $entryMacs = @(Get-EntryMacAddresses $Entry)
  $identityMacs = @(ConvertTo-StringArray (Get-ObjectProperty $Identity 'macAddresses'))
  foreach ($m in $identityMacs) { if ($entryMacs -contains $m) { return $true } }
  if ($entryMacs.Count -eq 0 -and $identityMacs.Count -eq 0) {
    $eh = [string](Get-ObjectProperty $machine 'hostName')
    $eu = [string](Get-ObjectProperty $machine 'userName')
    $ep = [string](Get-ObjectProperty $machine 'platform')
    $ih = [string](Get-ObjectProperty $Identity 'hostName')
    $iu = [string](Get-ObjectProperty $Identity 'userName')
    $ip = [string](Get-ObjectProperty $Identity 'platform')
    if ($eh -eq $ih -and $eu -eq $iu -and $ep -eq $ip) { return $true }
  }
  return $false
}

function Find-EccMachineEntry($Registry, $Identity){
  $entries = @(ConvertTo-Array (Get-ObjectProperty $Registry 'machines'))
  $identityKey = [string](Get-ObjectProperty $Identity 'machineKey')
  foreach ($entry in $entries) {
    $machine = Get-ObjectProperty $entry 'machine'
    $entryKey = [string](Get-ObjectProperty $machine 'machineKey')
    if (-not [string]::IsNullOrWhiteSpace($entryKey) -and $entryKey -eq $identityKey) { return $entry }
  }
  foreach ($entry in $entries) {
    if (Test-MachineEntryMatchesIdentity $entry $Identity) { return $entry }
  }
  return $null
}

function Update-EccLinkRegistry($Registry, $MachineEntry){
  $identity = Get-ObjectProperty $MachineEntry 'machine'
  $key = [string](Get-ObjectProperty $identity 'machineKey')
  $entries = @(ConvertTo-Array (Get-ObjectProperty $Registry 'machines'))
  $newMachines = @()
  foreach ($entry in $entries) {
    if (-not (Test-MachineEntryMatchesIdentity $entry $identity)) { $newMachines += $entry }
  }
  $newMachines += $MachineEntry
  $out = [ordered]@{
    schema = 'codex-ecc-machine-registry-v1'
    updatedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    linkFile = [string](Get-ObjectProperty $Registry 'linkFile')
    latestLinkedMachineKey = $key
    machines = @($newMachines)
  }
  $legacy = Get-ObjectProperty $Registry 'legacyLastSingleMachineLink'
  if ($legacy) { $out['legacyLastSingleMachineLink'] = $legacy }
  return $out
}

function Write-EccLinkRegistry($Registry, [string]$ProjectRoot){
  $path = Get-EccLinkPath $ProjectRoot
  Write-JsonFile $Registry $path
}

function Get-RegisteredMachineSummaries($Registry){
  $out = @()
  foreach ($entry in (ConvertTo-Array (Get-ObjectProperty $Registry 'machines'))) {
    $machine = Get-ObjectProperty $entry 'machine'
    $out += [pscustomobject]@{
      machineKey = [string](Get-ObjectProperty $machine 'machineKey')
      hostName = [string](Get-ObjectProperty $machine 'hostName')
      platform = [string](Get-ObjectProperty $machine 'platform')
      primaryMac = [string](Get-ObjectProperty $machine 'primaryMac')
      linkedAt = [string](Get-ObjectProperty $entry 'linkedAt')
      projectRoot = [string](Get-ObjectProperty $entry 'projectRoot')
      skillsRoot = [string](Get-ObjectProperty $entry 'skillsRoot')
      eccRepo = [string](Get-ObjectProperty $entry 'eccRepo')
      skillsDetected = [string](Get-ObjectProperty $entry 'skillsDetected')
    }
  }
  return @($out)
}

function Resolve-EccLinkForCurrentMachine([string]$ProjectRoot){
  $root = Normalize-RootPath $ProjectRoot
  $path = Get-EccLinkPath $root
  $identity = Get-CurrentMachineIdentity
  if (-not (Test-Path -LiteralPath $path)) {
    return [ordered]@{
      schema = 'codex-ecc-current-machine-resolution-v1'
      resolvedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
      status = 'missing_registry'
      linkFile = $path
      currentMachine = $identity
      registeredMachines = @()
      selected = $null
      validation = [ordered]@{}
    }
  }
  $registry = Read-EccLinkRegistry $root
  $entry = Find-EccMachineEntry $registry $identity
  if (-not $entry) {
    return [ordered]@{
      schema = 'codex-ecc-current-machine-resolution-v1'
      resolvedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
      status = 'missing_machine_entry'
      linkFile = $path
      currentMachine = $identity
      registeredMachines = @(Get-RegisteredMachineSummaries $registry)
      selected = $null
      validation = [ordered]@{}
    }
  }
  $projectRoot = [string](Get-ObjectProperty $entry 'projectRoot')
  $skillsRoot = [string](Get-ObjectProperty $entry 'skillsRoot')
  $globalAgents = [string](Get-ObjectProperty $entry 'globalAgents')
  $eccRepo = [string](Get-ObjectProperty $entry 'eccRepo')
  if ([string]::IsNullOrWhiteSpace($skillsRoot)) { $skillsRoot = $Global:SkillsRoot }
  if ([string]::IsNullOrWhiteSpace($globalAgents)) { $globalAgents = Join-Path $Global:CodexHome 'AGENTS.md' }
  if ([string]::IsNullOrWhiteSpace($eccRepo)) { $eccRepo = $Global:EccRepoPath }
  $skillsDetected = Count-SkillFolders $skillsRoot
  $projectRootExists = $false
  if (-not [string]::IsNullOrWhiteSpace($projectRoot)) { $projectRootExists = Test-Path -LiteralPath $projectRoot }
  $globalAgentsExists = $false
  if (-not [string]::IsNullOrWhiteSpace($globalAgents)) { $globalAgentsExists = Test-Path -LiteralPath $globalAgents }
  $eccRepoExists = $false
  if (-not [string]::IsNullOrWhiteSpace($eccRepo)) { $eccRepoExists = Test-Path -LiteralPath $eccRepo }
  $skillsRootExists = Test-Path -LiteralPath $skillsRoot
  $status = 'partial'
  if ($skillsDetected -gt 0 -and $globalAgentsExists) { $status = 'connected' }
  return [ordered]@{
    schema = 'codex-ecc-current-machine-resolution-v1'
    resolvedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    status = $status
    linkFile = $path
    currentMachine = $identity
    registeredMachines = @(Get-RegisteredMachineSummaries $registry)
    selected = $entry
    validation = [ordered]@{
      projectRootExists = $projectRootExists
      skillsRootExists = $skillsRootExists
      skillsDetected = $skillsDetected
      globalAgentsExists = $globalAgentsExists
      eccRepoExists = $eccRepoExists
      projectRoot = $projectRoot
      skillsRoot = $skillsRoot
      globalAgents = $globalAgents
      eccRepo = $eccRepo
    }
  }
}
