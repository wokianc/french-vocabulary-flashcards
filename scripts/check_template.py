#!/usr/bin/env python3
from __future__ import annotations
import argparse, os, re, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]

REQUIRED = [
    'AGENTS.md', 'README.md', 'PROJECT_BRIEF.md', 'USER_GUIDE.md',
    'docs/READING_MAP.md', 'docs/MODULE_INDEX.md', 'docs/PROJECT_STATE.md', 'docs/PROJECT_CONTEXT.md',
    'docs/FEATURES_AND_SCOPE.md', 'docs/ARCHITECTURE.md', 'docs/DEFAULT_EXPECTATIONS.md',
    'docs/FEATURE_DEVELOPMENT_PROTOCOL.md', 'docs/CHANGE_RADIUS_ISOLATION.md',
    'docs/SELF_CHECK_SELF_TEST_SELF_HEAL.md', 'docs/QUALITY_GATES.md',
    'docs/DOCUMENT_POLICY.md', 'docs/HANDOFF_PROTOCOL.md', 'docs/TESTING.md',
    'docs/SECURITY.md', 'docs/ECC_INTEGRATION.md', 'docs/ECC_SKILLS_STATUS.md',
    'docs/GLOSSARY.md', 'docs/RELAY_TESTING.md',
    'docs/specs/local_web_admin_server_codex_spec_detailed_v2.md',
    'docs/specs/mobile_app_codex_spec_detailed_v2.md',
    '.codex-skills-link.json',
    'ECC_MENU.bat', 'ECC_MENU.sh', 'docs/worklog/TASKS_INDEX.md', 'docs/worklog/CURRENT_TASK.md',
    'LICENSE', 'CONTRIBUTING.md', 'SECURITY.md',
]

FORBIDDEN_IN_APP = [
    'AGENTS.md','README.md','PROJECT_BRIEF.md','USER_GUIDE.md','CLAUDE.md',
    'Makefile','docs','scripts','CURRENT_TASK.md','TASKS_INDEX.md',
    '.codex-skills-link.json','.codex-ecc-link.json'
]

GENERATED_DIR_NAMES = {
    '.dart_tool',
    '.gradle',
    '.venv',
    '.symlinks',
    '__pycache__',
    'build',
    'coverage',
    'dist',
    'node_modules',
    'pods',
    'ephemeral',
}

PLACEHOLDER_RE = re.compile(r'待确认|待填写|TBD|TODO')
CLOSED_RE = re.compile(r'状态[：:]\s*(done|cancelled|superseded|archived)', re.I)

def rel(p: Path) -> str:
    return str(p.relative_to(ROOT)).replace('\\','/')

def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument('--strict', action='store_true', help='treat warnings as failure')
    args = ap.parse_args()
    errors: list[str] = []
    warnings: list[str] = []

    def err(msg): errors.append(msg); print(f'ERROR: {msg}')
    def warn(msg): warnings.append(msg); print(f'WARN:  {msg}')
    def ok(msg): print(f'OK:    {msg}')

    os.chdir(ROOT)

    for item in REQUIRED:
        if not (ROOT / item).is_file():
            err(f'缺少必需文件：{item}')
    for d in ['APP','APP/local_web_admin_server','APP/mobile_app','docs','docs/specs','docs/research','docs/qa','docs/delivery','docs/global','docs/worklog/tasks']:
        if not (ROOT / d).is_dir():
            err(f'缺少必需目录：{d}')

    app = ROOT / 'APP'
    if app.exists():
        ok('APP/ 存在')
        for item in FORBIDDEN_IN_APP:
            if (app / item).exists():
                err(f'APP/ 中发现 AI 控制文件或目录：APP/{item}')
        suspicious = []
        for p in app.rglob('*'):
            if not p.is_file():
                continue
            rel_parts = p.relative_to(app).parts
            if any(part.lower() in GENERATED_DIR_NAMES for part in rel_parts[:-1]):
                continue
            name = p.name.lower()
            if name.startswith('task_') and name.endswith('.md'):
                suspicious.append(rel(p))
            if name in {'.env'} or name.endswith(('.tmp','.temp','.dump','.har','.trace','.log')):
                suspicious.append(rel(p))
            if name.startswith(('debug_','ai_','scratch')):
                suspicious.append(rel(p))
        if suspicious:
            warn('APP/ 中发现疑似临时/敏感/任务文件：' + ', '.join(suspicious[:20]))
    else:
        err('缺少 APP/ 目录')

    for item in ['PROJECT_BRIEF.md','docs/PROJECT_STATE.md','docs/FEATURES_AND_SCOPE.md','docs/ARCHITECTURE.md','docs/TESTING.md']:
        p = ROOT / item
        if p.exists():
            count = len(PLACEHOLDER_RE.findall(p.read_text(encoding='utf-8', errors='ignore')))
            if count >= 10:
                warn(f'{item} 中占位符较多（{count}），项目可能尚未 kickoff')
            elif count:
                ok(f'{item} 仍有少量占位符（{count}）')

    index = ROOT / 'docs/worklog/TASKS_INDEX.md'
    tasks = ROOT / 'docs/worklog/tasks'
    if index.exists() and tasks.exists():
        index_text = index.read_text(encoding='utf-8', errors='ignore')
        for task in tasks.glob('TASK_*.md'):
            if task.name == '_TASK_TEMPLATE.md':
                continue
            text = task.read_text(encoding='utf-8', errors='ignore')
            if task.name not in index_text:
                warn(f'孤儿任务文件未登记：{rel(task)}')
            if CLOSED_RE.search(text):
                err(f'已关闭任务仍残留：{rel(task)}。应沉淀长期文档后删除。')
        if re.search(r'\|\s*(done|cancelled|superseded|archived)\s*\|', index_text, re.I):
            err('TASKS_INDEX.md 中疑似仍保留已关闭任务状态')

    if (ROOT / 'docs/worklog/archive').exists():
        warn('检测到 docs/worklog/archive/；v3 默认不使用 archive')

    if not (ROOT / '.github/copilot-instructions.md').exists():
        warn('缺少 .github/copilot-instructions.md，跨工具兼容性下降')

    print('\n----------------------------------------')
    print(f'检查完成：错误 {len(errors)}，警告 {len(warnings)}')
    print('----------------------------------------')
    if errors:
        return 2
    if warnings and args.strict:
        return 1
    if warnings:
        return 1
    return 0

if __name__ == '__main__':
    raise SystemExit(main())
