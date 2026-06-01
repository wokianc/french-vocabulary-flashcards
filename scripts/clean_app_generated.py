#!/usr/bin/env python3
from __future__ import annotations

import argparse
import shutil
from pathlib import Path


GENERATED_DIRS = (
    Path("APP/mobile_app/build"),
    Path("APP/mobile_app/.dart_tool"),
    Path("APP/mobile_app/.plugin_symlinks"),
    Path("APP/mobile_app/android/.gradle"),
    Path("APP/mobile_app/ios/Pods"),
    Path("APP/mobile_app/ios/.symlinks"),
    Path("APP/mobile_app/ios/Flutter/ephemeral"),
    Path("APP/mobile_app/linux/flutter/ephemeral"),
    Path("APP/mobile_app/macos/Flutter/ephemeral"),
    Path("APP/mobile_app/windows/flutter/ephemeral"),
    Path("APP/local_web_admin_server/.venv"),
    Path("APP/local_web_admin_server/frontend/dist"),
    Path("APP/local_web_admin_server/frontend/node_modules"),
    Path("APP/local_web_admin_server/backend/.pytest_cache"),
    Path("APP/local_web_admin_server/frontend/.vitest"),
    Path("APP/local_web_admin_server/frontend/coverage"),
)
GENERATED_FILE_PATTERNS = (
    "**/__pycache__",
    "**/.pytest_cache",
)
SCAN_EXCLUDED_PARTS = {
    ".venv",
    "node_modules",
    "build",
    ".dart_tool",
    ".gradle",
    "Pods",
    "ephemeral",
}


def main() -> int:
    parser = argparse.ArgumentParser(
        description="List or remove generated APP artifacts without touching source files."
    )
    parser.add_argument(
        "--apply",
        action="store_true",
        help="Actually remove generated artifacts. Without this, only lists targets.",
    )
    args = parser.parse_args()

    repo_root = Path.cwd().resolve()
    app_root = (repo_root / "APP").resolve()
    if not app_root.is_dir():
        print(f"ERROR: APP directory not found: {app_root}")
        return 2

    targets = _collect_targets(repo_root, app_root)
    if not targets:
        print("OK: no generated APP artifacts found.")
        return 0

    action = "Removing" if args.apply else "Would remove"
    for target in targets:
        print(f"{action}: {target.relative_to(repo_root)} ({_format_size(target)})")
        if args.apply:
            if target.is_dir():
                shutil.rmtree(target)
            elif target.exists():
                target.unlink()

    if not args.apply:
        print("Dry run only. Re-run with --apply to remove these paths.")
    return 0


def _collect_targets(repo_root: Path, app_root: Path) -> list[Path]:
    targets: set[Path] = set()
    for relative in GENERATED_DIRS:
        target = (repo_root / relative).resolve()
        if target.exists():
            _ensure_inside_app(target, app_root)
            targets.add(target)

    for pattern in GENERATED_FILE_PATTERNS:
        for target in app_root.glob(pattern):
            if any(part in SCAN_EXCLUDED_PARTS for part in target.parts):
                continue
            if target.exists():
                _ensure_inside_app(target.resolve(), app_root)
                targets.add(target.resolve())

    return sorted(targets, key=lambda item: item.as_posix())


def _ensure_inside_app(path: Path, app_root: Path) -> None:
    try:
        path.relative_to(app_root)
    except ValueError as exc:
        raise RuntimeError(f"Refusing to clean path outside APP: {path}") from exc


def _format_size(path: Path) -> str:
    if path.is_file():
        size = path.stat().st_size
    elif path.is_dir():
        size = sum(item.stat().st_size for item in path.rglob("*") if item.is_file())
    else:
        size = 0
    if size >= 1024 * 1024 * 1024:
        return f"{size / (1024 * 1024 * 1024):.2f} GB"
    if size >= 1024 * 1024:
        return f"{size / (1024 * 1024):.2f} MB"
    if size >= 1024:
        return f"{size / 1024:.2f} KB"
    return f"{size} B"


if __name__ == "__main__":
    raise SystemExit(main())
