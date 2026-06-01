#!/usr/bin/env python3
from __future__ import annotations

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
BACKEND_ROOT = ROOT / "APP" / "local_web_admin_server" / "backend"
FRONTEND_ROOT = ROOT / "APP" / "local_web_admin_server" / "frontend"
MOBILE_ROOT = ROOT / "APP" / "mobile_app"


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Run the local regression gate for root, Web/Admin, and mobile."
    )
    parser.add_argument("--skip-backend", action="store_true")
    parser.add_argument("--skip-frontend", action="store_true")
    parser.add_argument("--skip-mobile", action="store_true")
    parser.add_argument("--skip-mobile-build", action="store_true")
    parser.add_argument(
        "--install-frontend",
        action="store_true",
        help="Run npm install if frontend node_modules is missing.",
    )
    args = parser.parse_args()

    failures: list[str] = []
    _run(["python", "scripts/check_template.py"], ROOT, failures)

    if not args.skip_backend:
        backend_python = os.environ.get("BACKEND_PYTHON", sys.executable)
        _run([backend_python, "-m", "pytest"], BACKEND_ROOT, failures)

    if not args.skip_frontend:
        if args.install_frontend and not (FRONTEND_ROOT / "node_modules").exists():
            _run([_npm(), "install"], FRONTEND_ROOT, failures)
        _run([_npm(), "run", "lint"], FRONTEND_ROOT, failures)
        _run([_npm(), "run", "typecheck"], FRONTEND_ROOT, failures)
        _run([_npm(), "run", "test", "--", "--run"], FRONTEND_ROOT, failures)
        _run([_npm(), "run", "build"], FRONTEND_ROOT, failures)

    if not args.skip_mobile:
        flutter = shutil.which("flutter")
        if flutter is None:
            failures.append("flutter not found on PATH")
            print("FAIL: flutter not found on PATH")
        else:
            _run([flutter, "analyze"], MOBILE_ROOT, failures)
            _run([flutter, "test"], MOBILE_ROOT, failures)
            if not args.skip_mobile_build:
                _run([flutter, "build", "apk", "--debug"], MOBILE_ROOT, failures)

    _run(["python", "scripts/check_app_clean.py", "APP"], ROOT, failures)

    if failures:
        print("\nQuality gate failed:")
        for failure in failures:
            print(f"- {failure}")
        return 1

    print("\nQuality gate passed.")
    return 0


def _run(command: list[str], cwd: Path, failures: list[str]) -> None:
    printable = " ".join(command)
    print(f"\n==> {printable}")
    result = subprocess.run(command, cwd=cwd, check=False)
    if result.returncode != 0:
        failures.append(f"{printable} (exit {result.returncode})")


def _npm() -> str:
    return "npm.cmd" if os.name == "nt" else "npm"


if __name__ == "__main__":
    raise SystemExit(main())
