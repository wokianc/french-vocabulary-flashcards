param([string]$ProjectRoot)
. (Join-Path $PSScriptRoot 'common.ps1')
try {
  if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { $ProjectRoot = Split-Path -Parent $PSScriptRoot }
  if (-not (Test-Path -LiteralPath $ProjectRoot)) { throw ('Project folder does not exist: ' + $ProjectRoot) }
  $root = Normalize-RootPath $ProjectRoot
  if ($Global:EccIsWindows -and $root -match '^[A-Za-z]:\\Windows\\System32$') { throw 'Project root was detected as System32. Run the BAT from the fully extracted template folder.' }
  Write-Info ('Project root: ' + $root)

  $machine = Get-CurrentMachineIdentity
  Write-Info ('Machine key: ' + $machine['machineKey'])
  Write-Info ('Machine host: ' + $machine['hostName'] + ', platform=' + $machine['platform'] + ', primary MAC=' + $machine['primaryMac'])

  $name = Split-Path -Leaf $root
  $parent = Split-Path -Parent $root
  $appDir = Join-Path $root 'APP'
  $tempRoot = Join-Path $parent 'AI Work Temp'
  $tempDir = Join-Path $tempRoot $name
  Ensure-Directory $appDir
  Ensure-Directory $tempDir
  Ensure-Directory (Join-RelativePath $root 'docs')
  Ensure-Directory (Join-RelativePath $root 'docs/worklog')
  Ensure-Directory (Join-RelativePath $root 'docs/worklog/tasks')
  Ensure-Directory (Join-RelativePath $root 'docs/worklog/logs')

  $required = @(
    'AGENTS.md','CHATGPT_PRO_PROJECT_KICKOFF.md','PROJECT_BRIEF.md','PROMPTS.md','USER_GUIDE.md',
    'docs/READING_MAP.md','docs/WORKFLOW.md','docs/ECC_INTEGRATION.md','docs/ECC_SKILLS_STATUS.md',
    'docs/PROJECT_STATE.md','docs/FEATURES_AND_SCOPE.md','docs/PRODUCT_EXPERIENCE.md','docs/PRODUCT_RESEARCH.md',
    'docs/ARCHITECTURE.md','docs/TESTING.md','docs/SECURITY.md','docs/QUALITY_GATES.md','docs/DOCUMENT_POLICY.md',
    'docs/HANDOFF_PROTOCOL.md','docs/RELAY_TESTING.md','docs/DELIVERY_CHECKLIST.md','docs/TASK_REPORT_TEMPLATE.md',
    'docs/DEFAULT_EXPECTATIONS.md','docs/FEATURE_DEVELOPMENT_PROTOCOL.md','docs/CHANGE_RADIUS_ISOLATION.md','docs/SELF_CHECK_SELF_TEST_SELF_HEAL.md',
    'docs/USER_DECISIONS.md','docs/RISKS_AND_DEBT.md','docs/BUSINESS_RULES.md','docs/GLOSSARY.md',
    'docs/worklog/TASKS_INDEX.md','docs/worklog/CURRENT_TASK.md','docs/worklog/tasks/_TASK_TEMPLATE.md'
  )
  $missing = @()
  foreach ($r in $required) { if (-not (Test-Path -LiteralPath (Join-RelativePath $root $r))) { $missing += $r } }
  if ($missing.Count -gt 0) {
    Write-Warn ('Missing template files: ' + ($missing -join ', '))
    Write-Warn 'The script will not generate or overwrite long documents. Verify the package was fully extracted.'
  } else { Write-Ok 'Required project docs exist.' }

  $skillsLink = Join-RelativePath $root '.codex-skills-link.json'
  if (Test-Path -LiteralPath $skillsLink) { Write-Ok ('Shared Codex skills link found: ' + $skillsLink) }
  else { Write-Warn 'Shared Codex skills link missing: .codex-skills-link.json' }

  $skillCount = Count-SkillFolders $Global:SkillsRoot
  $skillNames = Get-SkillNames $Global:SkillsRoot 160
  if ($skillCount -gt 0) { Write-Ok ('Shared Codex skills detected: ' + $skillCount + ' at ' + $Global:SkillsRoot) }
  else { Write-Warn 'Shared Codex skills were not detected. Check .codex-skills-link.json or set CODEX_SKILLS_ROOT.' }

  $globalAgents = Join-Path $Global:CodexHome 'AGENTS.md'
  if (Test-Path -LiteralPath $globalAgents) { Write-Ok ('Global Codex AGENTS: ' + $globalAgents) }
  else { Write-Warn 'Global Codex AGENTS.md was not detected.' }

  $manifest = Read-JsonSafe $Global:SkillManifestPath
  $commit = ''
  if ($manifest -and $manifest.eccCommit) { $commit = [string]$manifest.eccCommit }

  $entry = [ordered]@{
    schema = 'codex-ecc-machine-entry-v1'
    linkedAt = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    machine = $machine
    projectRoot = $root
    versionName = $name
    appDir = $appDir
    aiWorkTemp = $tempDir
    codexSkillsLink = $skillsLink
    skillsRoot = $Global:SkillsRoot
    skillsDetected = $skillCount
    globalAgents = $globalAgents
    codexHome = $Global:CodexHome
    skillManifest = $Global:SkillManifestPath
    globalInstallManifest = $Global:ManifestPath
    eccRepo = $Global:EccRepoPath
    eccCommit = $commit
    requiredMissing = @($missing)
    templateMode = 'french-vocab-codex-ecc-template-machine-aware'
  }

  $registryLock = $null
  try {
    $registryLock = Acquire-EccRegistryLock $root
    $registry = Read-EccLinkRegistry $root
    $registry = Update-EccLinkRegistry $registry $entry
    Write-EccLinkRegistry $registry $root
  } finally {
    Release-EccRegistryLock $registryLock
  }
  Write-Ok ('Machine-aware ECC registry updated: ' + (Get-EccLinkPath $root))

  $doc = Join-RelativePath $root 'docs/ECC_SKILLS_STATUS.md'
  Ensure-Directory (Split-Path -Parent $doc)
  $lines = @()
  $lines += '# docs/ECC_SKILLS_STATUS.md'
  $lines += ''
  $lines += 'Purpose: records the current project connection to the shared Codex skills library and ECC compatibility layer.'
  $lines += ''
  $lines += '## Status for this machine'
  $lines += ''
  $lines += ('- Updated at: ' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))
  $lines += ('- Machine key: ' + $machine['machineKey'])
  $lines += ('- Host: ' + $machine['hostName'])
  $lines += ('- Platform: ' + $machine['platform'])
  $lines += ('- Primary MAC: ' + $machine['primaryMac'])
  $lines += ('- MAC addresses: ' + (($machine['macAddresses']) -join ', '))
  $lines += ('- Project root on this machine: ' + $root)
  $lines += ('- APP dir on this machine: ' + $appDir)
  $lines += ('- AI temp dir on this machine: ' + $tempDir)
  $lines += ('- Codex skills link registry: ' + $skillsLink)
  $lines += ('- Shared Codex skills root on this machine: ' + $Global:SkillsRoot)
  $lines += ('- Skills detected: ' + $skillCount)
  $lines += ('- Global AGENTS on this machine: ' + $globalAgents)
  $lines += ('- ECC repo on this machine: ' + $Global:EccRepoPath)
  if (-not [string]::IsNullOrWhiteSpace($commit)) { $lines += ('- ECC commit: ' + (Short-Hash $commit)) }
  $lines += ('- Link registry: ' + (Get-EccLinkPath $root))
  $lines += ('- Resolver: ECC_MENU option 3 or scripts/resolve_ecc_for_current_machine.ps1')
  $lines += ''
  $lines += '## Registered machines in this shared project'
  $lines += ''
  $summaries = @(Get-RegisteredMachineSummaries $registry)
  if ($summaries.Count -gt 0) {
    foreach ($s in $summaries) {
      $lines += ('- ' + $s.machineKey + ' | host=' + $s.hostName + ' | platform=' + $s.platform + ' | primaryMac=' + $s.primaryMac + ' | skills=' + $s.skillsDetected)
      $lines += ('  - projectRoot: ' + $s.projectRoot)
      $lines += ('  - skillsRoot: ' + $s.skillsRoot)
      $lines += ('  - eccRepo: ' + $s.eccRepo)
    }
  } else { $lines += '- None registered.' }
  $lines += ''
  $lines += '## Codex rules'
  $lines += ''
  $lines += '- Before using skills in a shared/LAN folder, resolve the current machine entry first.'
  $lines += '- First read `.codex-skills-link.json`, match by CODEX_MACHINE_ID, hostname, or MAC address, then read `<skillsRoot>/AGENTS.md` and `<skillsRoot>/SKILL_REGISTRY.md`.'
  $lines += '- Windows: run ECC_MENU option 5 for daily preflight, or option 3 then option 4.'
  $lines += '- macOS/Linux with PowerShell 7: run ./ECC_MENU.sh daily, or ./ECC_MENU.sh resolve then ./ECC_MENU.sh check.'
  $lines += '- Use the machine-specific skillsRoot/globalAgents/eccRepo returned by the resolver, not the latest linked machine from another computer.'
  $lines += '- If skill count is greater than 0, use relevant shared Codex skills automatically.'
  $lines += '- If skill count is 0, stop and tell the user to fix `.codex-skills-link.json` or set CODEX_SKILLS_ROOT for this computer.'
  $lines += '- If a skill does not trigger, diagnose path, SKILL.md, permissions, context budget, and matching description.'
  $lines += '- A large skill library may not be fully listed by Codex; that alone is not a failure.'
  $lines += ''
  if ($missing.Count -gt 0) {
    $lines += '## Missing template files'
    $lines += ''
    foreach ($m in $missing) { $lines += ('- ' + $m) }
    $lines += ''
  }
  $lines += '## Skill name preview'
  $lines += ''
  if ($skillNames.Count -gt 0) { foreach ($s in $skillNames) { $lines += ('- ' + $s) } }
  else { $lines += '- None detected.' }
  Set-Content -LiteralPath $doc -Encoding UTF8 -Value $lines

  if ($missing.Count -gt 0 -or $skillCount -eq 0) {
    Write-Warn 'Link completed with warnings. See docs/ECC_SKILLS_STATUS.md.'
    exit 2
  }
  Write-Ok 'Project linked to shared Codex skills + ECC for this machine.'
  Write-Ok ('AI temp dir: ' + $tempDir)
  exit 0
} catch {
  Write-Fail $_.Exception.Message
  exit 1
}
