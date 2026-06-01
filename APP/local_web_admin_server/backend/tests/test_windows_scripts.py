from __future__ import annotations

import ctypes
import os
import re
import subprocess
from pathlib import Path

import pytest


WEB_ROOT = Path(__file__).resolve().parents[2]
INSTALLER = WEB_ROOT / "install_local_web_env_robust.bat"
STARTER = WEB_ROOT / "start_local_web_admin.bat"
LOG_DIR = WEB_ROOT / "logs"

pytestmark = pytest.mark.skipif(os.name != "nt", reason="Windows BAT scripts")


@pytest.fixture(autouse=True)
def clean_installer_logs():
    before = set(LOG_DIR.glob("install_env_*.log")) if LOG_DIR.exists() else set()
    yield
    after = set(LOG_DIR.glob("install_env_*.log")) if LOG_DIR.exists() else set()
    for log_file in after - before:
        log_file.unlink(missing_ok=True)


def run_bat(script: Path, *args: str, timeout: int = 90) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        ["cmd.exe", "/d", "/c", str(script), *args],
        cwd=WEB_ROOT,
        capture_output=True,
        encoding="utf-8",
        errors="replace",
        timeout=timeout,
        check=False,
    )


def is_admin() -> bool:
    try:
        return bool(ctypes.windll.shell32.IsUserAnAdmin())
    except Exception:
        return False


def test_installer_help_is_non_installing():
    result = run_bat(INSTALLER, "--help")

    assert result.returncode == 0
    assert "French Vocabulary Local Web Admin installer" in result.stdout
    assert "--check-only" in result.stdout
    assert "--no-pause" in result.stdout


def test_installer_check_only_verifies_current_tools_without_installing():
    result = run_bat(INSTALLER, "--check-only", "--no-pause", timeout=120)

    assert result.returncode == 0
    assert "[SUCCESS] Check-only verification passed." in result.stdout
    assert "Git verified" in result.stdout
    assert "Python verified" in result.stdout
    assert "Node.js and npm verified" in result.stdout
    assert "No installation or dependency folders were created." in result.stdout


def test_installer_unknown_option_fails_and_writes_log():
    before = set(LOG_DIR.glob("install_env_*.log")) if LOG_DIR.exists() else set()

    result = run_bat(INSTALLER, "--no-pause", "--unknown-option")

    assert result.returncode == 1
    assert "[ERROR] Unknown installer option: --unknown-option" in result.stdout
    created_logs = set(LOG_DIR.glob("install_env_*.log")) - before
    matching_logs = [
        log_file
        for log_file in created_logs
        if "FAILED: Unknown installer option: --unknown-option"
        in log_file.read_text(encoding="utf-8", errors="replace")
    ]
    assert len(matching_logs) == 1
    log_text = matching_logs[0].read_text(encoding="utf-8", errors="replace")
    assert "FAILED: Unknown installer option: --unknown-option" in log_text


def test_installer_non_admin_path_is_clear_without_self_elevation():
    if is_admin():
        pytest.skip("Non-admin failure path is only meaningful in a non-admin shell.")

    result = run_bat(INSTALLER, "--no-self-elevate", "--no-pause")

    assert result.returncode == 1
    assert "Administrator permission is required" in result.stdout
    assert "[FAILED]" in result.stdout
    assert "Log file:" in result.stdout


def test_start_script_help_and_unknown_option_are_automation_safe():
    help_result = run_bat(STARTER, "--help")
    bad_result = run_bat(STARTER, "--no-pause", "--unknown-option")

    assert help_result.returncode == 0
    assert "French Vocabulary Local Web Admin starter" in help_result.stdout
    assert "--no-pause" in help_result.stdout
    assert bad_result.returncode == 1
    assert "[ERROR] Unknown option: --unknown-option" in bad_result.stdout
    assert "Press any key" not in bad_result.stdout


def test_windows_scripts_have_required_safety_and_control_flow_markers():
    installer = INSTALLER.read_text(encoding="utf-8", errors="replace")
    starter = STARTER.read_text(encoding="utf-8", errors="replace")
    combined = f"{installer}\n{starter}"

    assert "Get-Date -Format yyyyMMdd_HHmmss_fff" in installer
    assert "[guid]::NewGuid()" in installer
    assert 'set "FAILED_STEP=frontend production build failed"' in installer
    assert "goto FAIL" in installer
    assert "Existing .venv has an unusable pip. Recreating .venv" in installer
    assert 'set "FAILED_STEP=Failed to remove damaged Python virtual environment"' in installer
    assert "pip upgrade failed. Recreating .venv and retrying once" in installer
    assert "Backend dependency install failed. Recreating .venv and retrying once" in installer
    assert ":recreate_backend_venv" in installer
    assert "build_frontend_prod.ps1" in installer
    assert "call :MAYBE_PAUSE" in starter
    assert 'set "PROJECT_ROOT=%ROOT%"' in starter
    assert 'if "%PROJECT_ROOT:~-1%"=="\\" set "PROJECT_ROOT=%PROJECT_ROOT:~0,-1%"' in starter
    assert "frontend\\dist\\index.html was not found. Building the admin UI" in starter
    assert "build_frontend_prod.ps1" in starter
    assert "Frontend production build failed." in starter
    assert "Frontend production build did not create frontend\\dist\\index.html" in starter
    assert "FRENCH_VOCAB_SERVER_PORT" in starter

    forbidden_patterns = [
        r"\brm\s+-rf\b",
        r"git\s+reset\s+--hard",
        r"\bDROP\s+TABLE\b",
        r"npm\s+publish",
        r"--no-verify",
        r"password\s*=",
        r"token\s*=",
        r"secret\s*=",
        r"api_key\s*=",
    ]
    for pattern in forbidden_patterns:
        assert re.search(pattern, combined, re.IGNORECASE) is None


def test_windows_scripts_use_crlf_line_endings_for_cmd_label_compatibility():
    for script in (INSTALLER, STARTER):
        data = script.read_bytes()
        assert b"\r\n" in data
        assert data.count(b"\n") == data.count(b"\r\n")
