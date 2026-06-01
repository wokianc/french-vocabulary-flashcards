from __future__ import annotations

from concurrent.futures import ThreadPoolExecutor
import sqlite3
from datetime import UTC, datetime, timedelta
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app
from backend.app.repositories.auth_repository import AuthRepository
from backend.app.services.auth_service import AuthService


@pytest.fixture(autouse=True)
def clear_settings_cache_after_test():
    yield
    get_settings.cache_clear()


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _register_payload(username: str = "marie", device_id: str = "device-1") -> dict[str, str]:
    return {
        "username": username,
        "display_name": "Marie",
        "password": "Secur3Pass!",
        "device_id": device_id,
        "device_name": f"{device_id} iPhone",
        "platform": "ios",
    }


def _login_payload(username: str = "marie", device_id: str = "device-1") -> dict[str, str]:
    return {
        "username": username,
        "password": "Secur3Pass!",
        "device_id": device_id,
        "device_name": f"{device_id} iPhone",
        "platform": "ios",
    }


def _assert_auth_response_has_no_stored_secret_fields(
    payload: dict,
    *,
    allows_session_secret: bool,
) -> None:
    forbidden_fields = {
        "password",
        "password_hash",
        "password_salt",
        "password_algorithm",
        "session_token_hash",
        "token_hash",
    }
    for field in forbidden_fields:
        assert field not in payload
    if allows_session_secret:
        assert "session_token" in payload
    else:
        assert "session_token" not in payload


def test_register_creates_user_hashes_password_and_returns_session(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post("/api/auth/register", json=_register_payload())

    assert response.status_code == 201
    payload = response.json()
    assert payload["username"] == "marie"
    assert payload["active_device_count"] == 1
    assert payload["active_device_limit"] == 3
    assert payload["session_token"]
    assert "password" not in payload
    expires_at = datetime.fromisoformat(payload["expires_at"])
    assert expires_at - datetime.now(UTC) > timedelta(days=29)

    db = sqlite3.connect(tmp_path / "server.sqlite")
    password_row = db.execute(
        "SELECT password_hash, password_salt, password_algorithm FROM user_passwords"
    ).fetchone()
    assert password_row is not None
    assert password_row[0] != "Secur3Pass!"
    assert password_row[1]
    assert password_row[2].startswith("pbkdf2_")

    session_row = db.execute("SELECT session_token_hash FROM user_sessions").fetchone()
    assert session_row is not None
    assert session_row[0] != payload["session_token"]


def test_register_rejects_duplicate_username(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    first_response = client.post("/api/auth/register", json=_register_payload())

    duplicate_response = client.post(
        "/api/auth/register",
        json=_register_payload(device_id="device-2"),
    )

    assert first_response.status_code == 201
    assert duplicate_response.status_code == 409
    assert duplicate_response.json()["detail"] == "Username is unavailable"


def test_register_rejects_duplicate_username_case_insensitively(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    first_response = client.post("/api/auth/register", json=_register_payload(username="Marie"))

    duplicate_response = client.post(
        "/api/auth/register",
        json=_register_payload(username="marie", device_id="device-2"),
    )

    assert first_response.status_code == 201
    assert duplicate_response.status_code == 409
    assert duplicate_response.json()["detail"] == "Username is unavailable"


def test_register_obeys_mobile_registration_setting(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    settings = get_settings()
    AuthRepository(settings.database_path).set_mobile_registration_allowed(False)

    response = client.post("/api/auth/register", json=_register_payload())

    assert response.status_code == 403
    assert response.json()["detail"] == "Mobile registration is disabled"

    db = sqlite3.connect(tmp_path / "server.sqlite")
    setting_row = db.execute(
        "SELECT value, value_type FROM server_settings WHERE key = 'allow_mobile_registration'"
    ).fetchone()
    assert setting_row == ("false", "boolean")


def test_login_rejects_bad_password_without_account_leak(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/auth/register", json=_register_payload())

    response = client.post(
        "/api/auth/login",
        json={**_login_payload(), "password": "wrong-password"},
    )

    assert response.status_code == 401
    assert response.json()["detail"] == "Invalid username or password"


def test_login_rate_limit_blocks_repeated_attempts(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_RATE_LIMIT_AUTH_PER_WINDOW", "3")
    client = _client(tmp_path, monkeypatch)
    client.post("/api/auth/register", json=_register_payload())

    for _attempt in range(2):
        response = client.post(
            "/api/auth/login",
            json={**_login_payload(), "password": "wrong-password"},
        )
        assert response.status_code == 401

    limited_response = client.post(
        "/api/auth/login",
        json={**_login_payload(), "password": "wrong-password"},
    )

    assert limited_response.status_code == 429
    assert limited_response.json()["detail"] == (
        "Too many authentication attempts. Try again later."
    )


def test_auth_endpoints_require_bearer_token(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.get("/api/auth/session")

    assert response.status_code == 401
    assert response.headers["www-authenticate"] == "Bearer"
    assert response.json()["detail"] == "Missing bearer token"


def test_login_enforces_three_active_devices(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/auth/register", json=_register_payload(device_id="device-1"))

    for index in (2, 3):
        response = client.post(
            "/api/auth/login",
            json=_login_payload(device_id=f"device-{index}"),
        )
        assert response.status_code == 200

    response = client.post(
        "/api/auth/login",
        json=_login_payload(device_id="device-4"),
    )

    assert response.status_code == 403
    assert response.json()["detail"] == "Active device limit exceeded"


def test_concurrent_new_device_logins_do_not_exceed_device_limit(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/auth/register", json=_register_payload(device_id="device-1"))
    second_device_response = client.post("/api/auth/login", json=_login_payload(device_id="device-2"))
    assert second_device_response.status_code == 200

    def login_device(device_id: str) -> int:
        response = client.post("/api/auth/login", json=_login_payload(device_id=device_id))
        return response.status_code

    with ThreadPoolExecutor(max_workers=2) as executor:
        statuses = list(executor.map(login_device, ["device-3", "device-4"]))

    assert sorted(statuses) == [200, 403]
    db = sqlite3.connect(tmp_path / "server.sqlite")
    active_device_count = db.execute(
        "SELECT COUNT(*) FROM devices WHERE is_active = 1"
    ).fetchone()[0]
    assert active_device_count == 3


def test_login_allows_existing_device_when_limit_is_reached(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/auth/register", json=_register_payload(device_id="device-1"))

    for index in (2, 3):
        response = client.post(
            "/api/auth/login",
            json=_login_payload(device_id=f"device-{index}"),
        )
        assert response.status_code == 200

    response = client.post("/api/auth/login", json=_login_payload(device_id="device-1"))

    assert response.status_code == 200
    assert response.json()["active_device_count"] == 3


def test_w01_p0_auth_001_repeated_fourth_device_attempts_leave_no_partial_records(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/auth/register", json=_register_payload(device_id="device-1"))

    for index in (2, 3):
        response = client.post(
            "/api/auth/login",
            json=_login_payload(device_id=f"device-{index}"),
        )
        assert response.status_code == 200

    db = sqlite3.connect(tmp_path / "server.sqlite")
    before_counts = db.execute(
        """
        SELECT
            (SELECT COUNT(*) FROM devices) AS devices,
            (SELECT COUNT(*) FROM devices WHERE is_active = 1) AS active_devices,
            (SELECT COUNT(*) FROM user_sessions) AS sessions,
            (SELECT COUNT(*) FROM user_sessions WHERE revoked_at IS NULL) AS active_sessions
        """
    ).fetchone()

    for _attempt in range(3):
        response = client.post(
            "/api/auth/login",
            json=_login_payload(device_id="device-4"),
        )
        assert response.status_code == 403
        assert response.json()["detail"] == "Active device limit exceeded"

    after_failed_counts = db.execute(
        """
        SELECT
            (SELECT COUNT(*) FROM devices) AS devices,
            (SELECT COUNT(*) FROM devices WHERE is_active = 1) AS active_devices,
            (SELECT COUNT(*) FROM user_sessions) AS sessions,
            (SELECT COUNT(*) FROM user_sessions WHERE revoked_at IS NULL) AS active_sessions,
            (SELECT COUNT(*) FROM devices WHERE device_id = 'device-4') AS fourth_devices
        """
    ).fetchone()

    assert after_failed_counts[:4] == before_counts
    assert after_failed_counts[4] == 0

    relogin_response = client.post("/api/auth/login", json=_login_payload(device_id="device-1"))

    assert relogin_response.status_code == 200
    assert relogin_response.json()["active_device_count"] == 3
    final_counts = db.execute(
        """
        SELECT
            (SELECT COUNT(*) FROM devices) AS devices,
            (SELECT COUNT(*) FROM devices WHERE is_active = 1) AS active_devices,
            (SELECT COUNT(*) FROM user_sessions WHERE revoked_at IS NULL) AS active_sessions,
            (SELECT COUNT(*) FROM devices WHERE device_id = 'device-4') AS fourth_devices
        """
    ).fetchone()
    assert final_counts == (3, 3, 3, 0)


def test_w01_p0_auth_002_auth_responses_never_return_stored_secret_fields(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    register_response = client.post("/api/auth/register", json=_register_payload())
    login_response = client.post("/api/auth/login", json=_login_payload())
    session_secret = login_response.json()["session_token"]
    refresh_response = client.post(
        "/api/auth/refresh",
        headers={"Authorization": f"Bearer {session_secret}"},
    )
    session_response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {session_secret}"},
    )
    logout_response = client.post(
        "/api/auth/logout",
        headers={"Authorization": f"Bearer {session_secret}"},
    )

    assert register_response.status_code == 201
    assert login_response.status_code == 200
    assert refresh_response.status_code == 200
    assert session_response.status_code == 200
    assert logout_response.status_code == 204
    _assert_auth_response_has_no_stored_secret_fields(
        register_response.json(),
        allows_session_secret=True,
    )
    _assert_auth_response_has_no_stored_secret_fields(
        login_response.json(),
        allows_session_secret=True,
    )
    _assert_auth_response_has_no_stored_secret_fields(
        refresh_response.json(),
        allows_session_secret=False,
    )
    _assert_auth_response_has_no_stored_secret_fields(
        session_response.json(),
        allows_session_secret=False,
    )
    assert logout_response.text == ""

    db = sqlite3.connect(tmp_path / "server.sqlite")
    stored_session_hashes = [
        row[0] for row in db.execute("SELECT session_token_hash FROM user_sessions").fetchall()
    ]
    stored_password_rows = db.execute(
        "SELECT password_hash, password_salt FROM user_passwords"
    ).fetchall()
    assert session_secret not in stored_session_hashes
    assert all(len(stored_hash) == 64 for stored_hash in stored_session_hashes)
    assert all(value != "Secur3Pass!" for row in stored_password_rows for value in row)


def test_relogin_same_device_revokes_previous_session(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    first_response = client.post("/api/auth/register", json=_register_payload(device_id="device-1"))
    first_session_secret = first_response.json()["session_token"]

    second_response = client.post("/api/auth/login", json=_login_payload(device_id="device-1"))
    second_session_secret = second_response.json()["session_token"]

    old_session_response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {first_session_secret}"},
    )
    new_session_response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {second_session_secret}"},
    )

    assert second_response.status_code == 200
    assert second_session_secret != first_session_secret
    assert old_session_response.status_code == 401
    assert new_session_response.status_code == 200

    db = sqlite3.connect(tmp_path / "server.sqlite")
    active_session_count = db.execute(
        "SELECT COUNT(*) FROM user_sessions WHERE revoked_at IS NULL"
    ).fetchone()[0]
    assert active_session_count == 1


def test_expired_device_frees_active_device_slot(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/auth/register", json=_register_payload(device_id="device-1"))

    for index in (2, 3):
        response = client.post(
            "/api/auth/login",
            json=_login_payload(device_id=f"device-{index}"),
        )
        assert response.status_code == 200

    db = sqlite3.connect(tmp_path / "server.sqlite")
    device_1_record_id = db.execute(
        "SELECT id FROM devices WHERE device_id = 'device-1'"
    ).fetchone()[0]
    db.execute(
        "UPDATE user_sessions SET expires_at = ? WHERE device_record_id = ?",
        (datetime(2000, 1, 1, tzinfo=UTC).isoformat(), device_1_record_id),
    )
    db.commit()

    response = client.post("/api/auth/login", json=_login_payload(device_id="device-4"))

    assert response.status_code == 200
    assert response.json()["active_device_count"] == 3
    device_1_active = db.execute(
        "SELECT is_active FROM devices WHERE device_id = 'device-1'"
    ).fetchone()[0]
    assert device_1_active == 0


def test_refresh_extends_session_and_session_endpoint_reports_user(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    register_response = client.post("/api/auth/register", json=_register_payload())
    session_secret = register_response.json()["session_token"]
    original_expiry = datetime.fromisoformat(register_response.json()["expires_at"])

    refresh_response = client.post(
        "/api/auth/refresh",
        headers={"Authorization": f"Bearer {session_secret}"},
    )
    session_response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {session_secret}"},
    )

    assert refresh_response.status_code == 200
    assert datetime.fromisoformat(refresh_response.json()["expires_at"]) >= original_expiry
    assert session_response.status_code == 200
    assert session_response.json()["username"] == "marie"
    assert session_response.json()["is_active"] is True


def test_logout_revokes_session_and_deactivates_device(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    register_response = client.post("/api/auth/register", json=_register_payload())
    session_secret = register_response.json()["session_token"]

    logout_response = client.post(
        "/api/auth/logout",
        headers={"Authorization": f"Bearer {session_secret}"},
    )
    session_response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {session_secret}"},
    )

    assert logout_response.status_code == 204
    assert session_response.status_code == 401

    db = sqlite3.connect(tmp_path / "server.sqlite")
    device_row = db.execute("SELECT is_active FROM devices WHERE device_id = 'device-1'").fetchone()
    assert device_row == (0,)


def test_force_logout_device_revokes_sessions_for_future_admin_ui(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    register_response = client.post("/api/auth/register", json=_register_payload())
    session_secret = register_response.json()["session_token"]
    user_id = register_response.json()["user_id"]
    settings = get_settings()

    AuthService(AuthRepository(settings.database_path)).force_logout_device(
        user_id=user_id,
        device_id="device-1",
    )

    response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {session_secret}"},
    )

    assert response.status_code == 401

    db = sqlite3.connect(tmp_path / "server.sqlite")
    device_row = db.execute("SELECT is_active FROM devices WHERE device_id = 'device-1'").fetchone()
    assert device_row == (0,)


def test_register_validates_username_and_password(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/auth/register",
        json={**_register_payload(username="bad username"), "password": "short"},
    )

    assert response.status_code == 422


def test_expired_session_is_rejected(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    register_response = client.post("/api/auth/register", json=_register_payload())
    session_secret = register_response.json()["session_token"]

    db = sqlite3.connect(tmp_path / "server.sqlite")
    db.execute(
        "UPDATE user_sessions SET expires_at = ?",
        (datetime(2000, 1, 1, tzinfo=UTC).isoformat(),),
    )
    db.commit()

    response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {session_secret}"},
    )

    assert response.status_code == 401
