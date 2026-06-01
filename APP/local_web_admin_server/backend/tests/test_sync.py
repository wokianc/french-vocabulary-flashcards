from __future__ import annotations

import sqlite3
from datetime import UTC, datetime, timedelta
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.db import connect_database, initialize_database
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


def _auth_headers(client: TestClient) -> tuple[dict[str, str], str, str]:
    register_response = client.post(
        "/api/auth/register",
        json={
            "username": "marie",
            "display_name": "Marie",
            "password": "Secur3Pass!",
            "device_id": "device-1",
            "device_name": "Marie iPhone",
            "platform": "ios",
        },
    )
    assert register_response.status_code == 201
    payload = register_response.json()
    return (
        {"Authorization": f"Bearer {payload['session_token']}"},
        payload["user_id"],
        payload["session_token"],
    )


def _seed_library(tmp_path: Path) -> None:
    initialize_database(tmp_path / "server.sqlite")
    connection = connect_database(tmp_path / "server.sqlite")
    try:
        connection.executescript(
            """
            INSERT INTO libraries (id, name)
            VALUES ('default', 'Default French Library');

            INSERT INTO mobile_groups (id, library_id, name, sort_order)
            VALUES ('group-food', 'default', 'Food', 1);

            INSERT INTO cards (
                id,
                library_id,
                card_key,
                french_word,
                zh_translation,
                en_translation,
                initial_familiarity,
                is_archived
            )
            VALUES
              ('card-chat', 'default', 'chat_fr', 'chat', '猫', 'cat', 0, 0),
              ('card-chien', 'default', 'chien_fr', 'chien', '狗', 'dog', 0, 1);

            INSERT INTO noun_details (card_key, gender)
            VALUES ('chat_fr', 'm'), ('chien_fr', 'm');

            INSERT INTO card_group_memberships (id, mobile_group_id, card_key, sort_order)
            VALUES ('membership-chat', 'group-food', 'chat_fr', 1);
            """
        )
        connection.commit()
    finally:
        connection.close()


def test_sync_push_applies_user_state_and_pull_returns_changes(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    update_time = "2026-05-12T10:00:00+00:00"
    push_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "last_sync_at": None,
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 8,
                        "is_mastered": False,
                        "is_deleted_global": False,
                        "last_studied_at": update_time,
                        "updated_at": update_time,
                    }
                ],
                "user_element_visibility": [
                    {
                        "card_key": "chat_fr",
                        "element_key": "translation_block",
                        "is_visible": False,
                        "updated_at": update_time,
                    }
                ],
                "user_image_state": [
                    {
                        "card_key": "chat_fr",
                        "current_image_index": 2,
                        "is_hidden": True,
                        "updated_at": update_time,
                    }
                ],
                "user_text_overrides": [
                    {
                        "card_key": "chat_fr",
                        "field_key": "zh_translation",
                        "override_text": "猫；猫咪",
                        "updated_at": update_time,
                    }
                ],
                "user_deleted_cards": [],
                "user_group_removed_cards": [
                    {
                        "group_id": "group-food",
                        "card_key": "chat_fr",
                        "is_removed": True,
                        "updated_at": update_time,
                    }
                ],
            },
        },
    )

    assert push_response.status_code == 200
    push_payload = push_response.json()
    assert push_payload["accepted_count"] == 5
    assert push_payload["rejected_count"] == 0
    assert push_payload["ignored_count"] == 0
    assert push_payload["session_expires_at"]

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        card_state = connection.execute(
            """
            SELECT familiarity, mastered, deleted, last_studied_at, updated_at
            FROM user_card_states
            WHERE user_id = ? AND card_key = 'chat_fr'
            """,
            (user_id,),
        ).fetchone()
        visibility = connection.execute(
            """
            SELECT is_visible
            FROM user_element_visibility_states
            WHERE user_id = ? AND card_key = 'chat_fr' AND element_key = 'translation_block'
            """,
            (user_id,),
        ).fetchone()
        image_state = connection.execute(
            """
            SELECT active_image_index, is_hidden
            FROM user_image_states
            WHERE user_id = ? AND card_key = 'chat_fr'
            """,
            (user_id,),
        ).fetchone()
        override = connection.execute(
            """
            SELECT override_text
            FROM user_text_overrides
            WHERE user_id = ? AND card_key = 'chat_fr' AND field_key = 'zh_translation'
            """,
            (user_id,),
        ).fetchone()
        removal = connection.execute(
            """
            SELECT removed_at
            FROM user_group_removals
            WHERE user_id = ? AND mobile_group_id = 'group-food' AND card_key = 'chat_fr'
            """,
            (user_id,),
        ).fetchone()
    finally:
        connection.close()

    assert card_state == (8, 0, 0, update_time, update_time)
    assert visibility == (0,)
    assert image_state == (2, 1)
    assert override == ("猫；猫咪",)
    assert removal == (update_time,)

    pull_response = client.get(
        "/api/sync/pull",
        headers=headers,
        params={"since": "2026-05-12T09:00:00+00:00"},
    )

    assert pull_response.status_code == 200
    pull_payload = pull_response.json()
    assert pull_payload["changes"]["user_card_state"][0]["card_key"] == "chat_fr"
    assert pull_payload["changes"]["user_card_state"][0]["familiarity"] == 8
    assert pull_payload["changes"]["user_element_visibility"][0]["is_visible"] is False
    assert pull_payload["changes"]["user_image_state"][0]["current_image_index"] == 2
    assert pull_payload["changes"]["user_text_overrides"][0]["override_text"] == "猫；猫咪"
    assert pull_payload["changes"]["user_group_removed_cards"][0]["is_removed"] is True


def test_sync_conflict_uses_latest_updated_at(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    newer_time = "2026-05-12T12:00:00+00:00"
    older_time = "2026-05-12T11:59:00+00:00"
    first_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 9,
                        "is_mastered": False,
                        "updated_at": newer_time,
                    }
                ]
            },
        },
    )
    stale_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 3,
                        "is_mastered": False,
                        "updated_at": older_time,
                    }
                ]
            },
        },
    )

    assert first_response.status_code == 200
    assert stale_response.status_code == 200
    assert stale_response.json()["accepted_count"] == 0
    assert stale_response.json()["ignored_count"] == 1

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        row = connection.execute(
            """
            SELECT familiarity, updated_at
            FROM user_card_states
            WHERE user_id = ? AND card_key = 'chat_fr'
            """,
            (user_id,),
        ).fetchone()
    finally:
        connection.close()

    assert row == (9, newer_time)


def test_sync_normalizes_timestamp_offsets_for_conflicts_and_pull_since(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    initial_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 6,
                        "updated_at": "2026-05-12T08:00:00-02:00",
                    }
                ]
            },
        },
    )
    stale_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 2,
                        "updated_at": "2026-05-12T11:00:00+02:00",
                    }
                ]
            },
        },
    )
    pull_response = client.get(
        "/api/sync/pull",
        headers=headers,
        params={"since": "2026-05-12T09:30:00+00:00"},
    )

    assert initial_response.status_code == 200
    assert initial_response.json()["accepted_count"] == 1
    assert stale_response.status_code == 200
    assert stale_response.json()["accepted_count"] == 0
    assert stale_response.json()["ignored_count"] == 1
    assert pull_response.status_code == 200
    assert pull_response.json()["changes"]["user_card_state"][0]["familiarity"] == 6
    assert pull_response.json()["changes"]["user_card_state"][0]["updated_at"] == (
        "2026-05-12T10:00:00+00:00"
    )

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        row = connection.execute(
            """
            SELECT familiarity, updated_at
            FROM user_card_states
            WHERE user_id = ? AND card_key = 'chat_fr'
            """,
            (user_id,),
        ).fetchone()
    finally:
        connection.close()

    assert row == (6, "2026-05-12T10:00:00+00:00")


def test_sync_rejects_invalid_token(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/sync/push",
        headers={"Authorization": "Bearer invalid-token"},
        json={"device_id": "device-1", "changes": {"user_card_state": []}},
    )

    assert response.status_code == 401
    assert response.headers["www-authenticate"] == "Bearer"


def test_sync_rejects_mismatched_request_device_id(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-2",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 7,
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    }
                ]
            },
        },
    )

    assert response.status_code == 403

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        count = connection.execute(
            """
            SELECT COUNT(*)
            FROM user_card_states
            WHERE user_id = ?
            """,
            (user_id,),
        ).fetchone()[0]
    finally:
        connection.close()

    assert count == 0


def test_sync_rejects_invalid_changes_without_storing_them(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "missing_fr",
                        "familiarity": 7,
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    },
                    {
                        "card_key": "chat_fr",
                        "familiarity": 11,
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    },
                    {
                        "card_key": "chat_fr",
                        "familiarity": 7,
                        "updated_at": "not-a-timestamp",
                    },
                ],
                "user_element_visibility": [
                    {
                        "card_key": "chat_fr",
                        "element_key": "made_up_element",
                        "is_visible": True,
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    }
                ],
                "user_text_overrides": [
                    {
                        "card_key": "chat_fr",
                        "field_key": "unknown_field",
                        "override_text": "bad",
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    }
                ],
            },
        },
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["accepted_count"] == 0
    assert payload["rejected_count"] == 5
    assert {item["entity_type"] for item in payload["rejected_changes"]} == {
        "user_card_state",
        "user_element_visibility",
        "user_text_override",
    }

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        count = connection.execute(
            """
            SELECT COUNT(*)
            FROM user_card_states
            WHERE user_id = ?
            """,
            (user_id,),
        ).fetchone()[0]
    finally:
        connection.close()

    assert count == 0


def test_w01_p0_sync_001_mixed_valid_invalid_push_counts_and_persists_only_valid(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)
    updated_at = "2026-05-12T10:00:00+00:00"

    response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 6,
                        "is_mastered": False,
                        "updated_at": updated_at,
                    },
                    {
                        "card_key": "missing_fr",
                        "familiarity": 7,
                        "updated_at": updated_at,
                    },
                    {
                        "card_key": "chat_fr",
                        "familiarity": 11,
                        "updated_at": updated_at,
                    },
                ],
                "user_image_state": [
                    {
                        "card_key": "chat_fr",
                        "current_image_index": 5,
                        "is_hidden": True,
                        "updated_at": updated_at,
                    }
                ],
                "user_text_overrides": [
                    {
                        "card_key": "chat_fr",
                        "field_key": "zh_translation",
                        "override_text": "valid override",
                        "updated_at": updated_at,
                    }
                ],
                "user_group_removed_cards": [
                    {
                        "group_id": "missing-group",
                        "card_key": "chat_fr",
                        "is_removed": True,
                        "updated_at": updated_at,
                    }
                ],
            },
        },
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["accepted_count"] == 2
    assert payload["rejected_count"] == 4
    assert payload["ignored_count"] == 0
    assert {
        (item["entity_type"], item["reason"])
        for item in payload["rejected_changes"]
    } == {
        ("user_card_state", "unknown_card_key"),
        ("user_card_state", "invalid_familiarity"),
        ("user_image_state", "invalid_image_index"),
        ("user_group_removal", "unknown_group_id"),
    }

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        card_state = connection.execute(
            """
            SELECT card_key, familiarity, updated_at
            FROM user_card_states
            WHERE user_id = ?
            """,
            (user_id,),
        ).fetchall()
        image_count = connection.execute(
            "SELECT COUNT(*) FROM user_image_states WHERE user_id = ?",
            (user_id,),
        ).fetchone()[0]
        override = connection.execute(
            """
            SELECT override_text
            FROM user_text_overrides
            WHERE user_id = ? AND card_key = 'chat_fr' AND field_key = 'zh_translation'
            """,
            (user_id,),
        ).fetchone()
        removal_count = connection.execute(
            "SELECT COUNT(*) FROM user_group_removals WHERE user_id = ?",
            (user_id,),
        ).fetchone()[0]
        sync_events = connection.execute(
            "SELECT entity_type, entity_key FROM sync_events ORDER BY entity_type"
        ).fetchall()
        sync_log = connection.execute(
            """
            SELECT status, accepted_count, rejected_count
            FROM sync_logs
            WHERE direction = 'push'
            ORDER BY started_at DESC
            LIMIT 1
            """
        ).fetchone()
    finally:
        connection.close()

    assert card_state == [("chat_fr", 6, updated_at)]
    assert image_count == 0
    assert override == ("valid override",)
    assert removal_count == 0
    assert sync_events == [
        ("user_card_state", "chat_fr"),
        ("user_text_override", "chat_fr:zh_translation"),
    ]
    assert sync_log == ("partial", 2, 4)


def test_w01_p0_sync_001_unknown_sync_entity_is_rejected_without_partial_apply(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 6,
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    }
                ],
                "unknown_entity": [
                    {
                        "card_key": "chat_fr",
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    }
                ],
            },
        },
    )

    assert response.status_code == 422

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        stored_count = connection.execute(
            "SELECT COUNT(*) FROM user_card_states WHERE user_id = ?",
            (user_id,),
        ).fetchone()[0]
        sync_log_count = connection.execute(
            "SELECT COUNT(*) FROM sync_logs WHERE direction = 'push'"
        ).fetchone()[0]
    finally:
        connection.close()

    assert stored_count == 0
    assert sync_log_count == 0


def test_w01_p0_sync_002_latest_wins_with_timezone_offsets_and_stale_ignored(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    newer_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 9,
                        "updated_at": "2026-05-12T08:00:00-02:00",
                    }
                ]
            },
        },
    )
    stale_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 1,
                        "updated_at": "2026-05-12T11:00:00+02:00",
                    }
                ]
            },
        },
    )
    pull_response = client.get(
        "/api/sync/pull",
        headers=headers,
        params={"since": "2026-05-12T09:59:59+00:00"},
    )

    assert newer_response.status_code == 200
    assert newer_response.json()["accepted_count"] == 1
    assert stale_response.status_code == 200
    assert stale_response.json()["accepted_count"] == 0
    assert stale_response.json()["ignored_count"] == 1
    assert stale_response.json()["rejected_changes"][0]["reason"] == "stale_update"
    assert pull_response.status_code == 200
    pulled_state = pull_response.json()["changes"]["user_card_state"][0]
    assert pulled_state["familiarity"] == 9
    assert pulled_state["updated_at"] == "2026-05-12T10:00:00+00:00"

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        row = connection.execute(
            """
            SELECT familiarity, updated_at
            FROM user_card_states
            WHERE user_id = ? AND card_key = 'chat_fr'
            """,
            (user_id,),
        ).fetchone()
    finally:
        connection.close()

    assert row == (9, "2026-05-12T10:00:00+00:00")


def test_sync_rejects_invalid_pull_since_timestamp(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, _, _ = _auth_headers(client)

    response = client.get(
        "/api/sync/pull",
        headers=headers,
        params={"since": "not-a-timestamp"},
    )

    assert response.status_code == 400
    assert response.json()["detail"] == "Invalid since timestamp"


def test_sync_text_override_restore_is_accepted_and_pulled_as_tombstone(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    set_time = "2026-05-12T10:00:00+00:00"
    restore_time = "2026-05-12T10:05:00+00:00"
    set_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_text_overrides": [
                    {
                        "card_key": "chat_fr",
                        "field_key": "zh_translation",
                        "override_text": "猫咪",
                        "updated_at": set_time,
                    }
                ]
            },
        },
    )
    restore_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_text_overrides": [
                    {
                        "card_key": "chat_fr",
                        "field_key": "zh_translation",
                        "override_text": None,
                        "updated_at": restore_time,
                    }
                ]
            },
        },
    )
    stale_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_text_overrides": [
                    {
                        "card_key": "chat_fr",
                        "field_key": "zh_translation",
                        "override_text": "stale",
                        "updated_at": set_time,
                    }
                ]
            },
        },
    )
    pull_response = client.get(
        "/api/sync/pull",
        headers=headers,
        params={"since": "2026-05-12T10:04:59+00:00"},
    )

    assert set_response.status_code == 200
    assert set_response.json()["accepted_count"] == 1
    assert restore_response.status_code == 200
    assert restore_response.json()["accepted_count"] == 1
    assert restore_response.json()["rejected_count"] == 0
    assert stale_response.status_code == 200
    assert stale_response.json()["accepted_count"] == 0
    assert stale_response.json()["ignored_count"] == 1
    assert stale_response.json()["rejected_changes"][0]["reason"] == "stale_update"
    assert pull_response.status_code == 200
    pulled_override = pull_response.json()["changes"]["user_text_overrides"][0]
    assert pulled_override == {
        "card_key": "chat_fr",
        "field_key": "zh_translation",
        "override_text": None,
        "updated_at": restore_time,
    }

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        override_count = connection.execute(
            """
            SELECT COUNT(*)
            FROM user_text_overrides
            WHERE user_id = ? AND card_key = 'chat_fr' AND field_key = 'zh_translation'
            """,
            (user_id,),
        ).fetchone()[0]
        event = connection.execute(
            """
            SELECT operation, payload_json, updated_at
            FROM sync_events
            WHERE user_id = ?
              AND entity_type = 'user_text_override'
              AND entity_key = 'chat_fr:zh_translation'
            ORDER BY updated_at DESC
            LIMIT 1
            """,
            (user_id,),
        ).fetchone()
    finally:
        connection.close()

    assert override_count == 0
    assert event[0] == "delete"
    assert event[2] == restore_time
    assert '"override_text": null' in event[1]


def test_sync_group_restore_is_pulled_as_not_removed_tombstone(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, user_id, _ = _auth_headers(client)
    _seed_library(tmp_path)

    remove_time = "2026-05-12T10:00:00+00:00"
    restore_time = "2026-05-12T10:05:00+00:00"
    remove_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_group_removed_cards": [
                    {
                        "group_id": "group-food",
                        "card_key": "chat_fr",
                        "is_removed": True,
                        "updated_at": remove_time,
                    }
                ]
            },
        },
    )
    restore_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_group_removed_cards": [
                    {
                        "group_id": "group-food",
                        "card_key": "chat_fr",
                        "is_removed": False,
                        "updated_at": restore_time,
                    }
                ]
            },
        },
    )
    stale_response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_group_removed_cards": [
                    {
                        "group_id": "group-food",
                        "card_key": "chat_fr",
                        "is_removed": True,
                        "updated_at": remove_time,
                    }
                ]
            },
        },
    )
    pull_response = client.get(
        "/api/sync/pull",
        headers=headers,
        params={"since": "2026-05-12T10:04:59+00:00"},
    )

    assert remove_response.status_code == 200
    assert remove_response.json()["accepted_count"] == 1
    assert restore_response.status_code == 200
    assert restore_response.json()["accepted_count"] == 1
    assert restore_response.json()["rejected_count"] == 0
    assert stale_response.status_code == 200
    assert stale_response.json()["accepted_count"] == 0
    assert stale_response.json()["ignored_count"] == 1
    assert stale_response.json()["rejected_changes"][0]["reason"] == "stale_update"
    assert pull_response.status_code == 200
    pulled_removal = pull_response.json()["changes"]["user_group_removed_cards"][0]
    assert pulled_removal == {
        "group_id": "group-food",
        "mobile_group_id": "group-food",
        "card_key": "chat_fr",
        "is_removed": False,
        "removed": False,
        "updated_at": restore_time,
    }

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        removal_count = connection.execute(
            """
            SELECT COUNT(*)
            FROM user_group_removals
            WHERE user_id = ? AND mobile_group_id = 'group-food' AND card_key = 'chat_fr'
            """,
            (user_id,),
        ).fetchone()[0]
        event = connection.execute(
            """
            SELECT operation, payload_json, updated_at
            FROM sync_events
            WHERE user_id = ?
              AND entity_type = 'user_group_removal'
              AND entity_key = 'group-food:chat_fr'
            ORDER BY updated_at DESC
            LIMIT 1
            """,
            (user_id,),
        ).fetchone()
    finally:
        connection.close()

    assert removal_count == 0
    assert event[0] == "delete"
    assert event[2] == restore_time
    assert '"is_removed": false' in event[1]


def test_sync_refreshes_session_and_device_last_seen(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, _, _ = _auth_headers(client)
    _seed_library(tmp_path)

    old_seen = (datetime.now(UTC) - timedelta(days=2)).isoformat()
    old_expiry = (datetime.now(UTC) + timedelta(days=1)).isoformat()
    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        connection.execute("UPDATE devices SET last_seen_at = ?", (old_seen,))
        connection.execute("UPDATE user_sessions SET expires_at = ?, last_seen_at = ?", (old_expiry, old_seen))
        connection.commit()
    finally:
        connection.close()

    response = client.post(
        "/api/sync/push",
        headers=headers,
        json={
            "device_id": "device-1",
            "changes": {
                "user_card_state": [
                    {
                        "card_key": "chat_fr",
                        "familiarity": 10,
                        "is_mastered": True,
                        "updated_at": "2026-05-12T10:00:00+00:00",
                    }
                ]
            },
        },
    )

    assert response.status_code == 200
    new_expiry = datetime.fromisoformat(response.json()["session_expires_at"])
    assert new_expiry - datetime.now(UTC) > timedelta(days=29)

    connection = sqlite3.connect(tmp_path / "server.sqlite")
    try:
        device_seen = connection.execute(
            "SELECT last_seen_at FROM devices WHERE device_id = 'device-1'"
        ).fetchone()[0]
        session_seen = connection.execute(
            "SELECT last_seen_at FROM user_sessions"
        ).fetchone()[0]
    finally:
        connection.close()

    assert device_seen != old_seen
    assert session_seen != old_seen


def test_sync_full_pushes_then_pulls_current_changes(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    headers, _, _ = _auth_headers(client)
    _seed_library(tmp_path)

    response = client.post(
        "/api/sync/full",
        headers=headers,
        json={
            "device_id": "device-1",
            "since": "2026-05-12T09:00:00+00:00",
            "changes": {
                "user_deleted_cards": [
                    {
                        "card_key": "chien_fr",
                        "is_deleted_global": True,
                        "updated_at": "2026-05-12T10:30:00+00:00",
                    }
                ]
            },
        },
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["push"]["accepted_count"] == 1
    assert payload["pull"]["changes"]["user_deleted_cards"][0]["card_key"] == "chien_fr"
    assert payload["pull"]["changes"]["user_deleted_cards"][0]["is_deleted_global"] is True
