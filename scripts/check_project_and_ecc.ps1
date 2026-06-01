param([string]$ProjectRoot)
. (Join-Path $PSScriptRoot 'common.ps1')
try {
  if ([string]::IsNullOrWhiteSpace($ProjectRoot)) { $ProjectRoot = Split-Path -Parent $PSScriptRoot }
  $root = Normalize-RootPath $ProjectRoot
  Write-Info ('Project: ' + $root)

  $items = @(
    'AGENTS.md','CHATGPT_PRO_PROJECT_KICKOFF.md','PROJECT_BRIEF.md','PROMPTS.md','USER_GUIDE.md','APP','docs',
    '.codex-skills-link.json',
    'docs/READING_MAP.md','docs/WORKFLOW.md','docs/ECC_INTEGRATION.md','docs/ECC_SKILLS_STATUS.md',
    'docs/PROJECT_STATE.md','docs/FEATURES_AND_SCOPE.md','docs/PRODUCT_EXPERIENCE.md','docs/PRODUCT_RESEARCH.md',
    'docs/ARCHITECTURE.md','docs/TESTING.md','docs/SECURITY.md','docs/QUALITY_GATES.md','docs/DOCUMENT_POLICY.md',
    'docs/HANDOFF_PROTOCOL.md','docs/RELAY_TESTING.md','docs/DELIVERY_CHECKLIST.md','docs/TASK_REPORT_TEMPLATE.md',
    'docs/DEFAULT_EXPECTATIONS.md','docs/FEATURE_DEVELOPMENT_PROTOCOL.md','docs/CHANGE_RADIUS_ISOLATION.md','docs/SELF_CHECK_SELF_TEST_SELF_HEAL.md',
    'docs/USER_DECISIONS.md','docs/RISKS_AND_DEBT.md','docs/BUSINESS_RULES.md','docs/GLOSSARY.md',
    'docs/worklog/TASKS_INDEX.md','docs/worklog/CURRENT_TASK.md','docs/worklog/tasks/_TASK_TEMPLATE.md'
  )
  $bad = @()
  foreach ($i in $items) {
    $p = Join-RelativePath $root $i
    if (Test-Path -LiteralPath $p) { Write-Ok ('Exists: ' + $i) } else { Write-Warn ('Missing: ' + $i); $bad += $i }
  }

  $parent = Split-Path -Parent $root
  $name = Split-Path -Leaf $root
  $tempDir = Join-Path (Join-Path $parent 'AI Work Temp') $name
  if (Test-Path -LiteralPath $tempDir) { Write-Ok ('AI temp folder exists: ' + $tempDir) } else { Write-Warn ('AI temp folder missing: ' + $tempDir) }

  $resolution = Resolve-EccLinkForCurrentMachine $root
  $status = [string](Get-ObjectProperty $resolution 'status')
  $validation = Get-ObjectProperty $resolution 'validation'
  $linkOk = $false
  if ($status -eq 'connected' -or $status -eq 'partial') {
    $linkOk = $true
    $currentMachine = Get-ObjectProperty $resolution 'currentMachine'
    Write-Ok ('Machine-specific ECC link found: ' + (Get-ObjectProperty $currentMachine 'machineKey'))
    Write-Info ('Resolved status: ' + $status)
  } elseif ($status -eq 'missing_machine_entry') {
    Write-Warn 'Project link registry exists, but this machine is not registered. Run ECC_MENU.bat link on this computer.'
  } else {
    Write-Warn 'Project link registry missing. Run ECC_MENU.bat link.'
  }

  $skillsRoot = [string](Get-ObjectProperty $validation 'skillsRoot')
  if ([string]::IsNullOrWhiteSpace($skillsRoot)) { $skillsRoot = $Global:SkillsRoot }
  $count = Count-SkillFolders $skillsRoot
  $skillsLink = Join-RelativePath $root '.codex-skills-link.json'
  if (Test-Path -LiteralPath $skillsLink) { Write-Ok 'Shared Codex skills registry exists: .codex-skills-link.json' } else { Write-Warn 'Shared Codex skills registry missing: .codex-skills-link.json' }
  if ($count -gt 0) { Write-Ok ('Shared Codex skills for this machine: ' + $count + ' at ' + $skillsRoot) } else { Write-Warn ('Shared Codex skills were not detected for this machine at ' + $skillsRoot) }

  $globalAgents = [string](Get-ObjectProperty $validation 'globalAgents')
  if ([string]::IsNullOrWhiteSpace($globalAgents)) { $globalAgents = Join-Path $Global:CodexHome 'AGENTS.md' }
  if (Test-Path -LiteralPath $globalAgents) { Write-Ok ('Global Codex AGENTS for this machine: ' + $globalAgents) } else { Write-Warn ('Global Codex AGENTS missing for this machine: ' + $globalAgents) }

  $link = Get-EccLinkPath $root
  if (Test-Path -LiteralPath $link) { Write-Ok 'Project machine registry exists: .codex-ecc-link.json' } else { Write-Warn 'Project machine registry missing. Run ECC_MENU.bat link.' }

  $index = Join-RelativePath $root 'docs/worklog/TASKS_INDEX.md'
  $taskDir = Join-RelativePath $root 'docs/worklog/tasks'
  if ((Test-Path -LiteralPath $index) -and (Test-Path -LiteralPath $taskDir)) {
    $indexText = Get-Content -Raw -LiteralPath $index
    $tasks = @(Get-ChildItem -LiteralPath $taskDir -Filter 'TASK_*.md' -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -ne '_TASK_TEMPLATE.md' })
    foreach ($t in $tasks) {
      if ($indexText -notmatch [regex]::Escape($t.Name)) { Write-Warn ('Task is not listed in TASKS_INDEX.md: ' + $t.Name) }
      $tt = Get-Content -Raw -LiteralPath $t.FullName
      if ($tt -match '(done|cancelled|superseded|archived)') { Write-Warn ('Closed task may still be present: ' + $t.Name) }
    }
  }

  if ($bad.Count -eq 0 -and $count -gt 0 -and $linkOk) { Write-Ok 'Project/ECC check passed for this machine.'; exit 0 }
  Write-Warn 'Project/ECC check has warnings.'
  exit 2
} catch { Write-Fail $_.Exception.Message; exit 1 }
