param([switch]$AssumeYes)
. (Join-Path $PSScriptRoot 'common.ps1')

if ($Global:EccIsWindows -and -not (Test-IsAdmin)) { Write-Fail 'Please run this BAT as Administrator.'; exit 1 }
if (-not $Global:EccIsWindows) { Write-Warn 'Non-Windows mode: Git/Node/npm must already be installed. This script will not use sudo or Homebrew automatically.' }
Ensure-Directory (Join-Path $Global:CodexHome 'logs')
$log = Join-Path (Join-Path $Global:CodexHome 'logs') ('ecc-install-' + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
try { Start-Transcript -Path $log -Force | Out-Null } catch {}

function Ensure-Git {
  $git = Get-GitExe
  if ($git) { Write-Ok ('Git exists: ' + ((& $git --version) -join ' ')); return $git }
  if (-not $Global:EccIsWindows) { throw 'Git was not found. Install Git first, then rerun this script.' }
  Write-Warn 'Git was not found. Installing Git for Windows.'
  $winget = Get-ExePath 'winget.exe'
  if ($winget) {
    Invoke-External -File $winget -Arguments @('install','--id','Git.Git','-e','--source','winget','--accept-package-agreements','--accept-source-agreements','--silent') -NoFail | Out-Null
    $git = Get-GitExe
    if ($git) { Write-Ok ('Git installed: ' + $git); return $git }
  }
  Write-Warn 'winget did not install Git. Downloading latest Git for Windows installer.'
  $tmp = Join-Path $env:TEMP 'git-for-windows-latest.exe'
  try {
    $rel = Invoke-RestMethod 'https://api.github.com/repos/git-for-windows/git/releases/latest' -Headers @{ 'User-Agent'='codex-ecc-installer' }
    $asset = $rel.assets | Where-Object { $_.name -match '-64-bit\.exe$' -and $_.name -notmatch 'portable|minGit|debug|symbol' } | Select-Object -First 1
    if (-not $asset) { throw 'Git installer asset was not found.' }
    Invoke-WebRequest -UseBasicParsing -Uri $asset.browser_download_url -OutFile $tmp
    Invoke-External -File $tmp -Arguments @('/VERYSILENT','/NORESTART','/NOCANCEL','/CLOSEAPPLICATIONS') -NoFail | Out-Null
  } catch { Write-Fail ('Git auto install failed: ' + $_.Exception.Message); throw }
  $git = Get-GitExe
  if (-not $git) { throw 'Git is still unavailable after install.' }
  Write-Ok ('Git installed: ' + $git)
  return $git
}

function Ensure-NodeNpm {
  $npm = Get-NpmCmd
  if ($npm) {
    $node = Get-ExePath 'node'
    if (-not $node -and $Global:EccIsWindows) { $node = Get-ExePath 'node.exe' }
    $nodeVer = 'unknown'
    if ($node) { $nodeVer = ((& $node -v) -join ' ') }
    $npmVer = ((& $npm -v) -join ' ')
    Write-Ok ('Node/npm exists: node=' + $nodeVer + ', npm=' + $npmVer)
    return $npm
  }
  if (-not $Global:EccIsWindows) { throw 'Node.js/npm was not found. Install Node.js LTS first, then rerun this script.' }
  Write-Warn 'Node.js/npm was not found. Installing Node.js LTS.'
  $winget = Get-ExePath 'winget.exe'
  if ($winget) {
    Invoke-External -File $winget -Arguments @('install','--id','OpenJS.NodeJS.LTS','-e','--source','winget','--accept-package-agreements','--accept-source-agreements','--silent') -NoFail | Out-Null
    $npm = Get-NpmCmd
    if ($npm) { Write-Ok ('npm.cmd installed: ' + $npm); return $npm }
  }
  Write-Warn 'winget did not install Node.js. Downloading Node.js LTS MSI.'
  try {
    $arch = 'x64'
    if ($env:PROCESSOR_ARCHITECTURE -match 'ARM64') { $arch = 'arm64' }
    $index = Invoke-RestMethod 'https://nodejs.org/dist/index.json'
    $ver = $index | Where-Object { $_.lts } | Select-Object -First 1
    if (-not $ver) { throw 'Node.js LTS version was not found.' }
    $url = 'https://nodejs.org/dist/' + $ver.version + '/node-' + $ver.version + '-' + $arch + '.msi'
    $tmp = Join-Path $env:TEMP ('node-' + $ver.version + '-' + $arch + '.msi')
    Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp
    Invoke-External -File 'msiexec.exe' -Arguments @('/i',$tmp,'/qn','/norestart') -NoFail | Out-Null
  } catch { Write-Fail ('Node.js auto install failed: ' + $_.Exception.Message); throw }
  $npm = Get-NpmCmd
  if (-not $npm) { throw 'Node.js/npm is still unavailable after install.' }
  Write-Ok ('npm.cmd installed: ' + $npm)
  return $npm
}

function Ensure-CodexCli([string]$Npm) {
  Refresh-ToolPath
  $codex = Get-CodexCli
  if ($codex) { Write-Ok ('Codex CLI exists: ' + $codex); return }
  Write-Warn 'Codex CLI was not found. Installing @openai/codex. Codex App can still be used without this CLI.'
  Invoke-External -File $Npm -Arguments @('install','-g','@openai/codex') -NoFail | Out-Null
  Refresh-ToolPath
  $codex = Get-CodexCli
  if ($codex) { Write-Ok ('Codex CLI installed: ' + $codex) } else { Write-Warn 'Codex CLI is still unavailable; ignore this if you only use Codex App.' }
}

function Ensure-EccRepo([string]$Git) {
  $repo = $Global:EccRepoPath
  $base = Split-Path -Parent $repo
  Ensure-Directory $base
  if ($Global:EccIsWindows) {
    $system32Repo = 'C:\Windows\System32\everything-claude-code'
    if (Test-Path -LiteralPath $system32Repo) { Write-Warn 'Old ECC folder detected under System32. This script will not use it.' }
  }
  if (Test-Path -LiteralPath $repo) {
    if (Test-Path -LiteralPath (Join-Path $repo '.git')) { Write-Ok ('ECC repo exists: ' + $repo); return $repo }
    $backup = $repo + '.not_git_backup_' + (Get-Date -Format 'yyyyMMdd_HHmmss')
    Write-Warn ('Target exists but is not a git repo. Renaming to: ' + $backup)
    Rename-Item -LiteralPath $repo -NewName (Split-Path -Leaf $backup)
  }
  Write-Warn 'ECC repo was not found. Cloning ECC repo.'
  Invoke-External -File $Git -Arguments @('clone',$Global:EccRepoUrl,$repo) | Out-Null
  Write-Ok ('ECC repo cloned: ' + $repo)
  return $repo
}

function Compare-And-MaybeUpdateEcc([string]$Git, [string]$Repo) {
  $result = [ordered]@{ updated=$false; local=''; remote=''; branch='main'; dirty=$false; checked=$false }
  try {
    $local = ((& $Git -C $Repo rev-parse HEAD) -join '').Trim()
    $branch = ((& $Git -C $Repo rev-parse --abbrev-ref HEAD) -join '').Trim()
    if ([string]::IsNullOrWhiteSpace($branch) -or $branch -eq 'HEAD') { $branch = 'main' }
    $result.local = $local; $result.branch = $branch
    $code = Invoke-External -File $Git -Arguments @('-C',$Repo,'fetch','--prune','origin') -NoFail
    if ($code -ne 0) { Write-Warn 'Cannot reach GitHub to check ECC updates. Continuing with local repo.'; return $result }
    $remote = ((& $Git -C $Repo rev-parse ('origin/' + $branch)) -join '').Trim()
    $result.remote = $remote; $result.checked = $true
    if ($local -eq $remote) { Write-Ok ('ECC repo is current: ' + (Short-Hash $local)); return $result }
    $dirtyLines = @(& $Git -C $Repo status --porcelain)
    if ($dirtyLines.Count -gt 0) {
      $result.dirty = $true
      Write-Warn 'ECC repo has local changes. To avoid overwriting, it will not auto-update.'
      Write-Warn ('Local: ' + (Short-Hash $local) + ', remote: ' + (Short-Hash $remote))
      return $result
    }
    $doUpdate = $AssumeYes
    if (-not $doUpdate) {
      Write-Warn ('ECC update found: ' + (Short-Hash $local) + ' -> ' + (Short-Hash $remote))
      $ans = Read-Host 'Update ECC repo and global skills? Type Y to update, anything else to skip'
      if ($ans -match '^(Y|y)$') { $doUpdate = $true }
    }
    if ($doUpdate) {
      Invoke-External -File $Git -Arguments @('-C',$Repo,'pull','--ff-only','origin',$branch) | Out-Null
      $newLocal = ((& $Git -C $Repo rev-parse HEAD) -join '').Trim()
      $result.local = $newLocal; $result.updated = $true
      Write-Ok ('ECC repo updated: ' + (Short-Hash $newLocal))
    } else { Write-Warn 'ECC update skipped by user.' }
    return $result
  } catch { Write-Warn ('ECC update check failed: ' + $_.Exception.Message); return $result }
}

function Maybe-NpmInstall([string]$Npm, [string]$Repo, $RepoState) {
  $manifest = Read-JsonSafe $Global:ManifestPath
  $packageLock = Join-Path $Repo 'package-lock.json'
  $lockHash = Get-FileHashText $packageLock
  $nodeModules = Join-Path $Repo 'node_modules'
  $need = $false
  if (-not (Test-Path -LiteralPath $nodeModules)) { $need = $true }
  if (-not $manifest) { $need = $true }
  elseif ($manifest.packageLockHash -ne $lockHash) { $need = $true }
  elseif ($RepoState.updated) { $need = $true }
  if (-not $need) { Write-Ok 'ECC npm dependencies unchanged; skipping npm install.'; return }
  Write-Warn 'Running npm install for ECC repo.'
  Invoke-External -File $Npm -Arguments @('install') -WorkingDirectory $Repo | Out-Null
  Write-Ok 'npm install completed.'
}

function Sync-EccSkills([string]$Repo, [string]$Commit) {
  $sharedAgents = Join-Path $Global:SkillsRoot 'AGENTS.md'
  $sharedRegistry = Join-Path $Global:SkillsRoot 'SKILL_REGISTRY.md'
  if ((Test-Path -LiteralPath $sharedAgents) -and (Test-Path -LiteralPath $sharedRegistry)) {
    $detected = Count-SkillFolders $Global:SkillsRoot
    Ensure-Directory $Global:CodexHome
    $manifest = [ordered]@{
      syncedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
      machine = Get-CurrentMachineIdentity
      eccRepo = $Repo
      eccCommit = $Commit
      skillsRoot = $Global:SkillsRoot
      skippedReason = 'Shared categorized Codex skills library detected; do not flatten/sync ECC repo into this library.'
      skillsDetected = $detected
    }
    Write-JsonFile $manifest $Global:SkillManifestPath
    Write-Warn 'Shared Codex skills library detected. Skipping old ECC flat skill sync to avoid overwriting the curated library.'
    Write-Ok ('Shared skills detected: ' + $detected + ' at ' + $Global:SkillsRoot)
    return
  }
  Ensure-Directory $Global:SkillsRoot
  Ensure-Directory $Global:CodexHome
  $sourceMap = Get-EccSkillSources $Repo
  if ($sourceMap.Count -eq 0) { throw 'No ECC skills found under skills or .agents/skills.' }
  $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
  $backupRoot = Join-Path $Global:CodexHome ('ecc-skills-backups' + [IO.Path]::DirectorySeparatorChar + $stamp)
  $installed = 0; $updated = 0; $same = 0; $backedUp = 0
  $entries = @()
  foreach ($name in ($sourceMap.Keys | Sort-Object)) {
    $src = [string]$sourceMap[$name].path
    $srcType = [string]$sourceMap[$name].source
    $dst = Join-Path $Global:SkillsRoot $name
    $srcHash = Get-DirectoryHash $src
    $action = 'same'
    if (-not (Test-Path -LiteralPath $dst)) {
      Copy-Item -LiteralPath $src -Destination $dst -Recurse -Force
      $installed++
      $action = 'installed'
    } else {
      $dstHash = Get-DirectoryHash $dst
      if ($dstHash -eq $srcHash) {
        $same++
        $action = 'same'
      } else {
        Backup-Directory $dst $backupRoot | Out-Null
        Replace-Directory $src $dst
        $updated++; $backedUp++
        $action = 'updated_with_backup'
      }
    }
    $entries += [ordered]@{ name=$name; source=$srcType; hash=$srcHash; action=$action }
  }
  $manifest = [ordered]@{
    syncedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    machine = Get-CurrentMachineIdentity
    eccRepo = $Repo
    eccCommit = $Commit
    skillsRoot = $Global:SkillsRoot
    installed = $installed
    updated = $updated
    same = $same
    backedUp = $backedUp
    backupRoot = $backupRoot
    skills = $entries
  }
  Write-JsonFile $manifest $Global:SkillManifestPath
  Write-Ok ('Skills sync completed: installed=' + $installed + ', updated=' + $updated + ', same=' + $same + ', total=' + (Count-SkillFolders $Global:SkillsRoot))
  if ($backedUp -gt 0) { Write-Warn ('Old skills backed up to: ' + $backupRoot) }
}

function Update-GlobalCodexAgents {
  Ensure-Directory $Global:CodexHome
  $path = Join-Path $Global:CodexHome 'AGENTS.md'
  $begin = '<!-- CODEX_ECC_STARTER_GLOBAL_BEGIN -->'
  $end = '<!-- CODEX_ECC_STARTER_GLOBAL_END -->'
  $lines = @(
    '# Global Codex + ECC rules',
    '- If the project has AGENTS.md, project rules take priority.',
    '- Before using reusable skills in a shared/LAN project, resolve this machine entry from .codex-skills-link.json and .codex-ecc-link.json by running ECC_MENU.bat daily or scripts/resolve_ecc_for_current_machine.ps1.',
    '- Use the selected machine-specific shared Codex skills path from the resolver output.',
    '- For code work, invoke quality, testing, security, docs, UX, and research skills as needed.',
    '- If a skill is missing or not triggered, diagnose path, skill count, SKILL.md, permissions, and context budget before reporting.',
    '- Do not build low-quality demos for user-facing features; clarify, research, design, implement, verify, and update docs.',
    '- Do not modify secrets, deployment, production data, or old version folders unless the user explicitly approves.'
  )
  Update-MarkedBlock -Path $path -Begin $begin -End $end -BlockLines $lines
  Write-Ok ('Global Codex AGENTS updated: ' + $path)
}

try {
  Write-Info 'Starting shared Codex skills / ECC install/check.'
  Write-Info ('Platform: ' + $Global:EccPlatform)
  Write-Info ('ECC repo path: ' + $Global:EccRepoPath)
  Write-Info ('Skills root: ' + $Global:SkillsRoot)
  $git = Ensure-Git
  $npm = Ensure-NodeNpm
  Ensure-CodexCli $npm
  $repo = Ensure-EccRepo $git
  $repoState = Compare-And-MaybeUpdateEcc $git $repo
  $commit = $repoState.local
  if ([string]::IsNullOrWhiteSpace($commit)) { $commit = ((& $git -C $repo rev-parse HEAD) -join '').Trim() }
  Maybe-NpmInstall $npm $repo $repoState
  Sync-EccSkills $repo $commit
  Update-GlobalCodexAgents
  $lockHash = Get-FileHashText (Join-Path $repo 'package-lock.json')
  $globalManifest = [ordered]@{
    installedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    machine = Get-CurrentMachineIdentity
    platform = $Global:EccPlatform
    eccRepo = $repo
    eccCommit = $commit
    packageLockHash = $lockHash
    skillsRoot = $Global:SkillsRoot
    skillsDetected = Count-SkillFolders $Global:SkillsRoot
    codexHome = $Global:CodexHome
    globalAgents = Join-Path $Global:CodexHome 'AGENTS.md'
    log = $log
  }
  Write-JsonFile $globalManifest $Global:ManifestPath
  Write-Ok ('Done. Log: ' + $log)
  exit 0
} catch {
  Write-Fail $_.Exception.Message
  Write-Warn ('Log: ' + $log)
  exit 1
} finally {
  try { Stop-Transcript | Out-Null } catch {}
}
