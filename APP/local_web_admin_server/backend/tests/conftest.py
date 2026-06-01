from __future__ import annotations

import os
import shutil
import sys
import tempfile
from pathlib import Path

import pytest


_WEB_ROOT = Path(__file__).resolve().parents[2]
if str(_WEB_ROOT) not in sys.path:
    sys.path.insert(0, str(_WEB_ROOT))

_SESSION_RUNTIME_DIR = Path(tempfile.mkdtemp(prefix="french_vocab_pytest_"))
os.environ.setdefault("FRENCH_VOCAB_SERVER_DATA_DIR", str(_SESSION_RUNTIME_DIR))
os.environ.setdefault("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")


@pytest.fixture(autouse=True)
def reset_security_rate_limiters():
    from backend.app.security.rate_limit import reset_rate_limiters_for_tests

    reset_rate_limiters_for_tests()
    yield
    reset_rate_limiters_for_tests()


def pytest_sessionfinish() -> None:
    shutil.rmtree(_SESSION_RUNTIME_DIR, ignore_errors=True)
