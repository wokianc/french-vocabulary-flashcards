#!/usr/bin/env python3
from __future__ import annotations

import re
import sys
from pathlib import Path


FORBIDDEN_ROOT_FILES = {
    "AGENTS.md",
    "README.md",
    "PROJECT_BRIEF.md",
    "USER_GUIDE.md",
    "PROMPTS.md",
    "CLAUDE.md",
    "CHATGPT_PRO_PROJECT_KICKOFF.md",
    "TEMPLATE_REVIEW_AND_CHANGELOG.md",
    "Makefile",
    "CURRENT_TASK.md",
    "TASKS_INDEX.md",
    ".codex-skills-link.json",
    ".codex-ecc-link.json",
}
FORBIDDEN_ROOT_DIRS = {"docs", "scripts", "AI Work Temp", ".codex", ".cursor"}
GENERATED_DIRS = {
    ".dart_tool",
    ".gradle",
    ".venv",
    ".symlinks",
    "__pycache__",
    "build",
    "coverage",
    "dist",
    "node_modules",
    "Pods",
    "ephemeral",
}
SUSPICIOUS_SUFFIXES = {".tmp", ".temp", ".dump", ".har", ".trace", ".log"}
SECRET_RE = re.compile(
    r"("
    r"OPENAI_API_KEY|AWS_SECRET_ACCESS_KEY|"
    r"BEGIN (RSA |OPENSSH |EC )?PRIVATE KEY|"
    r"password\s*=\s*['\"][^'\"]+['\"]|"
    r"token\s*=\s*['\"][^'\"]{16,}['\"]|"
    r"api[_-]?key\s*=\s*['\"][^'\"]+['\"]"
    r")",
    re.IGNORECASE,
)


def main() -> int:
    app = Path(sys.argv[1]) if len(sys.argv) > 1 else Path("APP")
    app = app.resolve()
    errors: list[str] = []
    warnings: list[str] = []

    def err(message: str) -> None:
        errors.append(message)
        print(f"ERROR: {message}")

    def warn(message: str) -> None:
        warnings.append(message)
        print(f"WARN:  {message}")

    def ok(message: str) -> None:
        print(f"OK:    {message}")

    if not app.exists() or not app.is_dir():
        err(f"APP directory does not exist: {app}")
        return 2

    ok(f"Checking APP: {app}")
    _check_root_entries(app, err)
    _scan_files(app, warn)

    print("\n----------------------------------------")
    print(f"APP clean check completed: {len(errors)} errors, {len(warnings)} warnings")
    print("----------------------------------------")
    if errors:
        return 2
    if warnings:
        return 1
    ok("APP clean check passed")
    return 0


def _check_root_entries(app: Path, err) -> None:
    for child in app.iterdir():
        if child.name in FORBIDDEN_ROOT_FILES:
            err(f"APP/ must not contain root-level AI/project doc file: {child.name}")
        if child.is_dir() and child.name in FORBIDDEN_ROOT_DIRS:
            err(f"APP/ must not contain AI/document directory: {child.name}/")


def _scan_files(app: Path, warn) -> None:
    for path in app.rglob("*"):
        if not path.is_file() or _is_generated_path(path, app):
            continue

        rel = path.relative_to(app).as_posix()
        lower_name = path.name.lower()

        if lower_name == ".env":
            warn(f"Found .env; confirm it does not contain real secrets: {rel}")
        if lower_name.startswith("task_") and lower_name.endswith(".md"):
            warn(f"Found task document inside APP: {rel}")
        if path.suffix.lower() in SUSPICIOUS_SUFFIXES or lower_name.startswith(
            ("debug_", "ai_", "scratch")
        ):
            warn(f"Found suspicious temp/log file inside APP: {rel}")
        if _may_contain_secret(path):
            warn(f"Found possible secret/password/token text; review manually: {rel}")


def _is_generated_path(path: Path, app: Path) -> bool:
    try:
        rel_parts = path.relative_to(app).parts
    except ValueError:
        return False
    return any(part in GENERATED_DIRS for part in rel_parts)


def _may_contain_secret(path: Path) -> bool:
    try:
        if path.stat().st_size > 2_000_000:
            return False
        text = path.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        return False
    return SECRET_RE.search(text) is not None


if __name__ == "__main__":
    raise SystemExit(main())
