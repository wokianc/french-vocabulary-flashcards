from __future__ import annotations

import sqlite3
from datetime import UTC, datetime, timedelta
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app


@pytest.fixture(autouse=True)
def clear_settings_cache_after_test():
    yield
    get_settings.cache_clear()


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _create_user_payload(username: str = "marie") -> dict[str, str]:
    return {
        "username": username,
        "display_name": "Marie Curie",
        "password": "Secur3Pass!",
    }


def _login_payload(username: str = "marie", password: str = "Secur3Pass!") -> dict[str, str]:
    return {
        "username": username,
        "password": password,
        "device_id": "iphone-13",
        "device_name": "Marie's iPhone",
        "platform": "ios",
    }


def test_admin_can_create_user_without_returning_plaintext_password(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post("/api/admin/users", json=_create_user_payload())

    assert response.status_code == 201
    payload = response.json()
    assert payload["username"] == "marie"
    assert payload["display_name"] == "Marie Curie"
    assert payload["active_device_count"] == 0
    assert "password" not in payload

    db = sqlite3.connect(tmp_path / "server.sqlite")
    password_row = db.execute(
        "SELECT password_hash, password_salt, password_algorithm FROM user_passwords"
    ).fetchone()
    assert password_row is not None
    assert password_row[0] != "Secur3Pass!"
    assert password_row[1]
    assert password_row[2].startswith("pbkdf2_")


def test_admin_user_list_includes_device_limit_and_registration_setting(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/admin/users", json=_create_user_payload())

    response = client.get("/api/admin/users")

    assert response.status_code == 200
    payload = response.json()
    assert payload["active_device_limit"] == 3
    assert payload["allow_mobile_registration"] is True
    assert payload["users"][0]["username"] == "marie"
    assert payload["users"][0]["sync_summary"]["last_sync_at"] is None


def test_admin_routes_reject_non_local_clients(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    client = TestClient(create_app(), client=("192.168.1.23", 54321))

    response = client.get("/api/admin/users")

    assert response.status_code == 403
    assert response.json()["detail"] == (
        "Admin actions are only available from localhost until "
        "admin login is implemented."
    )


def test_admin_user_active_device_count_ignores_expired_sessions(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post("/api/admin/users", json=_create_user_payload())
    client.post("/api/auth/login", json=_login_payload())

    expired_at = (datetime.now(UTC) - timedelta(minutes=1)).isoformat()
    db = sqlite3.connect(tmp_path / "server.sqlite")
    db.execute(
        """
        UPDATE user_sessions
        SET expires_at = ?
        WHERE user_id = (SELECT id FROM users WHERE username = 'marie')
        """,
        (expired_at,),
    )
    db.commit()
    db.close()

    users_response = client.get("/api/admin/users")
    devices_response = client.get("/api/admin/devices")

    assert users_response.status_code == 200
    assert users_response.json()["users"][0]["active_device_count"] == 0
    assert users_response.json()["users"][0]["total_device_count"] == 1
    assert devices_response.status_code == 200
    assert devices_response.json()["devices"][0]["status"] == "inactive"


def test_admin_can_reset_password_without_exposing_new_secret(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    created = client.post("/api/admin/users", json=_create_user_payload()).json()

    reset_response = client.post(
        f"/api/admin/users/{created['id']}/reset-password",
        json={"password": "NouveauPass9!"},
    )
    old_login = client.post("/api/auth/login", json=_login_payload())
    new_login = client.post(
        "/api/auth/login",
        json=_login_payload("marie", "NouveauPass9!"),
    )

    assert reset_response.status_code == 200
    assert reset_response.json() == {"status": "password_reset"}
    assert old_login.status_code == 401
    assert new_login.status_code == 200
    assert "session_token" in new_login.json()


def test_admin_can_toggle_mobile_registration_setting(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    update_response = client.put(
        "/api/admin/settings/mobile-registration",
        json={"allow_mobile_registration": False},
    )
    setting_response = client.get("/api/admin/settings/mobile-registration")
    register_response = client.post(
        "/api/auth/register",
        json={
            "username": "mobile",
            "display_name": "Mobile User",
            "password": "Secur3Pass!",
            "device_id": "device-1",
            "device_name": "iPhone",
            "platform": "ios",
        },
    )

    assert update_response.status_code == 200
    assert update_response.json() == {"allow_mobile_registration": False}
    assert setting_response.status_code == 200
    assert setting_response.json() == {"allow_mobile_registration": False}
    assert register_response.status_code == 403
    assert register_response.json()["detail"] == "Mobile registration is disabled"


def test_admin_can_update_user_and_deactivation_revokes_sessions(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    created = client.post("/api/admin/users", json=_create_user_payload()).json()
    login = client.post("/api/auth/login", json=_login_payload()).json()

    update_response = client.patch(
        f"/api/admin/users/{created['id']}",
        json={"display_name": "Marie Updated", "is_active": False},
    )
    session_response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {login['session_token']}"},
    )

    assert update_response.status_code == 200
    assert update_response.json()["display_name"] == "Marie Updated"
    assert update_response.json()["is_active"] is False
    assert session_response.status_code == 401


def test_admin_can_force_logout_device_and_device_list_masks_fingerprint(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    created = client.post("/api/admin/users", json=_create_user_payload()).json()
    login = client.post("/api/auth/login", json=_login_payload()).json()

    device_list = client.get("/api/admin/devices")
    device = device_list.json()["devices"][0]
    force_response = client.post(f"/api/admin/devices/{device['id']}/force-logout")
    session_response = client.get(
        "/api/auth/session",
        headers={"Authorization": f"Bearer {login['session_token']}"},
    )
    refreshed_devices = client.get("/api/admin/devices").json()["devices"]

    assert device_list.status_code == 200
    assert device["user_id"] == created["id"]
    assert device["device_id_short"] == "ipho...e-13"
    assert "device_id" not in device
    assert device["status"] == "active"
    assert force_response.status_code == 200
    assert force_response.json() == {"status": "logged_out"}
    assert session_response.status_code == 401
    assert refreshed_devices[0]["status"] == "logged_out"
