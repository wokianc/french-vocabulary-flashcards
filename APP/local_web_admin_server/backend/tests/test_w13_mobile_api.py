from __future__ import annotations

import json
import sqlite3
from datetime import UTC, datetime, timedelta
from pathlib import Path

from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app


def _client(monkeypatch, tmp_path: Path) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _register_payload(username: str = "marie", device_id: str = "iphone-1") -> dict[str, str]:
    return {
        "username": username,
        "display_name": "Marie",
        "password": "Secur3Pass!",
        "device_id": device_id,
        "device_name": "Marie iPhone",
        "platform": "ios",
    }


def _login_payload(username: str = "marie", device_id: str = "iphone-1") -> dict[str, str]:
    return {
        "username": username,
        "password": "Secur3Pass!",
        "device_id": device_id,
        "device_name": "Marie iPhone",
        "platform": "ios",
    }


def _auth_headers(client: TestClient) -> dict[str, str]:
    response = client.post("/api/auth/register", json=_register_payload())
    assert response.status_code == 201
    return {"Authorization": f"Bearer {response.json()['session_token']}"}


def _seed_active_library(tmp_path: Path) -> Path:
    bundle_path = tmp_path / "bundles" / "library-default.zip"
    bundle_path.parent.mkdir(parents=True, exist_ok=True)
    bundle_path.write_bytes(b"fake-library-bundle")

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        connection.execute(
            """
            INSERT INTO libraries (id, name, active_version_id)
            VALUES ('default', 'Default French Library', 'version-1')
            """
        )
        connection.execute(
            """
            INSERT INTO library_versions (
              id, library_id, version, manifest_json, bundle_path, bundle_sha256,
              group_count, card_count, asset_count, created_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                "version-1",
                "default",
                "2026-05-12T120000Z_ab12cd",
                json.dumps(
                    {
                        "library_id": "default",
                        "library_name": "Default French Library",
                        "version": "2026-05-12T120000Z_ab12cd",
                    }
                ),
                str(bundle_path),
                "bundle-sha-123",
                1,
                1,
                1,
                "2026-05-12T12:00:00+00:00",
            ),
        )
        connection.execute(
            """
            INSERT INTO server_settings (key, value, value_type)
            VALUES ('active_library_id', 'default', 'string')
            ON CONFLICT(key) DO UPDATE SET value = excluded.value
            """
        )
        connection.commit()
    finally:
        connection.close()

    return bundle_path


def _seed_sync_content(tmp_path: Path) -> None:
    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        connection.execute(
            "INSERT INTO libraries (id, name) VALUES ('default', 'Default French Library')"
        )
        connection.execute(
            """
            INSERT INTO cards (
              id, library_id, card_key, french_word, zh_translation, en_translation
            )
            VALUES ('card-1', 'default', 'chat_fr', 'chat', '猫', 'cat')
            """
        )
        connection.execute(
            "INSERT INTO noun_details (card_key, gender) VALUES ('chat_fr', 'm')"
        )
        connection.execute(
            """
            INSERT INTO mobile_groups (id, library_id, name, sort_order)
            VALUES ('group-1', 'default', 'Animals', 1)
            """
        )
        connection.execute(
            """
            INSERT INTO card_group_memberships (id, mobile_group_id, card_key, sort_order)
            VALUES ('membership-1', 'group-1', 'chat_fr', 1)
            """
        )
        connection.commit()
    finally:
        connection.close()


def test_mobile_auth_aliases_match_existing_auth_contract(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        register_response = client.post(
            "/api/mobile/auth/register",
            json=_register_payload(username="mobileuser"),
        )
        login_response = client.post(
            "/api/mobile/auth/login",
            json=_login_payload(username="mobileuser"),
        )
        session_response = client.get(
            "/api/mobile/auth/session",
            headers={"Authorization": f"Bearer {login_response.json()['session_token']}"},
        )

    assert register_response.status_code == 201
    assert login_response.status_code == 200
    assert session_response.status_code == 200
    assert session_response.json()["username"] == "mobileuser"

    get_settings.cache_clear()


def test_mobile_library_endpoints_require_auth_and_report_not_built(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        no_auth_response = client.get("/api/mobile/library/version")
        headers = _auth_headers(client)
        version_response = client.get("/api/mobile/library/version", headers=headers)
        manifest_response = client.get("/api/mobile/library/manifest", headers=headers)

    assert no_auth_response.status_code == 401
    assert version_response.status_code == 200
    assert version_response.json()["library_version"] == "not_built"
    assert version_response.json()["has_active_library"] is False
    assert manifest_response.status_code == 404
    assert manifest_response.json()["detail"] == "No active library version"

    get_settings.cache_clear()


def test_library_manifest_and_bundle_use_active_library(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        headers = _auth_headers(client)
        _seed_active_library(tmp_path)

        manifest_response = client.get("/api/mobile/library/manifest", headers=headers)
        bundle_response = client.get("/api/mobile/library/bundle", headers=headers)

    assert manifest_response.status_code == 200
    manifest = manifest_response.json()
    assert manifest["library_id"] == "default"
    assert manifest["library_version"] == "2026-05-12T120000Z_ab12cd"
    assert manifest["group_count"] == 1
    assert manifest["card_count"] == 1
    assert manifest["asset_count"] == 1
    assert manifest["bundle_sha256"] == "bundle-sha-123"
    assert manifest["bundle_url"] == "/api/mobile/library/bundle"

    assert bundle_response.status_code == 200
    assert bundle_response.content == b"fake-library-bundle"
    assert bundle_response.headers["x-library-version"] == "2026-05-12T120000Z_ab12cd"
    assert bundle_response.headers["x-bundle-sha256"] == "bundle-sha-123"

    get_settings.cache_clear()


def test_sync_push_and_pull_round_trip_all_w13_state_groups(monkeypatch, tmp_path):
    now = "2026-05-12T12:00:00+00:00"
    with _client(monkeypatch, tmp_path) as client:
        headers = _auth_headers(client)
        _seed_sync_content(tmp_path)

        push_response = client.post(
            "/api/mobile/sync/push",
            headers=headers,
            json={
                "device_id": "iphone-1",
                "last_sync_at": "2026-05-12T11:00:00+00:00",
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "chat_fr",
                            "familiarity": 8,
                            "mastered": False,
                            "deleted": False,
                            "updated_at": now,
                        }
                    ],
                    "user_element_visibility": [
                        {
                            "card_key": "chat_fr",
                            "element_key": "zh_translation",
                            "is_visible": False,
                            "updated_at": now,
                        }
                    ],
                    "user_image_state": [
                        {
                            "card_key": "chat_fr",
                            "active_image_index": 2,
                            "is_hidden": True,
                            "updated_at": now,
                        }
                    ],
                    "user_text_overrides": [
                        {
                            "card_key": "chat_fr",
                            "field_key": "zh_translation",
                            "override_text": "猫咪",
                            "updated_at": now,
                        }
                    ],
                    "user_group_removed_cards": [
                        {
                            "mobile_group_id": "group-1",
                            "card_key": "chat_fr",
                            "removed": True,
                            "updated_at": now,
                        }
                    ],
                },
            },
        )
        pull_response = client.get(
            "/api/mobile/sync/pull?since=2026-05-12T00:00:00%2B00:00",
            headers=headers,
        )

    assert push_response.status_code == 200
    assert push_response.json()["accepted_count"] == 5
    assert push_response.json()["rejected_count"] == 0

    assert pull_response.status_code == 200
    pulled_changes = pull_response.json()["changes"]
    assert pulled_changes["user_card_state"][0]["card_key"] == "chat_fr"
    assert pulled_changes["user_card_state"][0]["familiarity"] == 8
    assert pulled_changes["user_element_visibility"][0]["is_visible"] is False
    assert pulled_changes["user_image_state"][0]["active_image_index"] == 2
    assert pulled_changes["user_text_overrides"][0]["override_text"] == "猫咪"
    assert pulled_changes["user_group_removed_cards"][0]["mobile_group_id"] == "group-1"

    get_settings.cache_clear()


def test_sync_latest_updated_at_wins_and_stale_changes_are_rejected(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        headers = _auth_headers(client)
        _seed_sync_content(tmp_path)
        newer = client.post(
            "/api/sync/push",
            headers=headers,
            json={
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "chat_fr",
                            "familiarity": 9,
                            "updated_at": "2026-05-12T12:00:00+00:00",
                        }
                    ]
                }
            },
        )
        older = client.post(
            "/api/sync/push",
            headers=headers,
            json={
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "chat_fr",
                            "familiarity": 1,
                            "updated_at": "2026-05-12T11:59:59+00:00",
                        }
                    ]
                }
            },
        )
        pull_response = client.get(
            "/api/sync/pull?since=2026-05-12T00:00:00%2B00:00",
            headers=headers,
        )

    assert newer.status_code == 200
    assert newer.json()["accepted_count"] == 1
    assert older.status_code == 200
    assert older.json()["accepted_count"] == 0
    assert older.json()["rejected_count"] == 1
    assert older.json()["rejections"][0]["reason"] == "stale_update"
    assert pull_response.json()["changes"]["user_card_state"][0]["familiarity"] == 9

    get_settings.cache_clear()


def test_sync_rejects_unknown_cards_and_invalid_state_values(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        headers = _auth_headers(client)
        _seed_sync_content(tmp_path)
        response = client.post(
            "/api/sync/push",
            headers=headers,
            json={
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "missing_fr",
                            "familiarity": 5,
                            "updated_at": "2026-05-12T12:00:00+00:00",
                        },
                        {
                            "card_key": "chat_fr",
                            "familiarity": 11,
                            "updated_at": "2026-05-12T12:00:00+00:00",
                        },
                    ],
                    "user_text_overrides": [
                        {
                            "card_key": "chat_fr",
                            "field_key": "unknown_field",
                            "override_text": "x",
                            "updated_at": "2026-05-12T12:00:00+00:00",
                        }
                    ],
                }
            },
        )

    assert response.status_code == 200
    payload = response.json()
    assert payload["accepted_count"] == 0
    assert payload["rejected_count"] == 3
    assert {rejection["reason"] for rejection in payload["rejections"]} == {
        "unknown_card_key",
        "invalid_familiarity",
        "invalid_field_key",
    }

    get_settings.cache_clear()


def test_sync_full_combines_push_and_pull(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        headers = _auth_headers(client)
        _seed_sync_content(tmp_path)
        response = client.post(
            "/api/mobile/sync/full",
            headers=headers,
            json={
                "since": (datetime(2026, 5, 12, tzinfo=UTC) - timedelta(days=1)).isoformat(),
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "chat_fr",
                            "familiarity": 6,
                            "updated_at": "2026-05-12T12:00:00+00:00",
                        }
                    ]
                },
            },
        )

    assert response.status_code == 200
    assert response.json()["push"]["accepted_count"] == 1
    assert response.json()["pull"]["changes"]["user_card_state"][0]["familiarity"] == 6

    get_settings.cache_clear()
