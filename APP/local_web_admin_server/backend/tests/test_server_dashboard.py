from __future__ import annotations

import sqlite3
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.db.connection import connect_database
from backend.app.main import create_app


@pytest.fixture(autouse=True)
def clear_settings_cache_after_test():
    yield
    get_settings.cache_clear()


def _client(
    tmp_path: Path,
    monkeypatch: pytest.MonkeyPatch,
    *,
    installer_log_dir: Path | None = None,
    client_address: tuple[str, int] = ("testclient", 50000),
) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_HOST", "0.0.0.0")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_PORT", "19016")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    if installer_log_dir is not None:
        monkeypatch.setenv("FRENCH_VOCAB_INSTALLER_LOG_DIR", str(installer_log_dir))
    get_settings.cache_clear()
    return TestClient(create_app(), client=client_address)


def _build_payload(tmp_path: Path) -> dict:
    media_path = tmp_path / "uploads" / "resources" / "w16" / "chat.jpg"
    media_path.parent.mkdir(parents=True, exist_ok=True)
    media_path.write_bytes(b"w16 fake image")

    return {
        "library_id": "default",
        "library_name": "Default French Library",
        "validation_error_count": 0,
        "validation_warning_count": 0,
        "validation_info_count": 0,
        "groups": [
            {
                "group_id": "animals",
                "name": "Animals",
                "sort_order": 1,
                "card_keys": ["chat_fr", "chien_fr"],
            }
        ],
        "cards": [
            {
                "card_key": "chat_fr",
                "french_word": "chat",
                "gender": "m",
                "zh_translation": "猫",
                "en_translation": "cat",
                "concept_explanation": "A common animal noun.",
                "example1_fr": "Un chat dort.",
                "example1_zh": "一只猫在睡觉。",
                "example1_en": "A cat sleeps.",
                "example2_fr": "",
                "example2_zh": "",
                "example2_en": "",
                "masc_singular": "chat",
                "masc_plural": "chats",
                "fem_singular": "0",
                "fem_plural": "0",
                "initial_familiarity": 2,
                "source_excel_file": "animals.xlsx",
                "source_sheet_name": "Animals",
                "source_row_number": 2,
                "media_assets": [
                    {
                        "asset_type": "image",
                        "asset_role": "image",
                        "asset_index": 1,
                        "original_filename": "chat.jpg",
                        "relative_path": "chat.jpg",
                        "source_path": "uploads/resources/w16/chat.jpg",
                        "mime_type": "image/jpeg",
                    }
                ],
            },
            {
                "card_key": "chien_fr",
                "french_word": "chien",
                "gender": "m",
                "zh_translation": "狗",
                "en_translation": "dog",
                "concept_explanation": "",
                "example1_fr": "",
                "example1_zh": "",
                "example1_en": "",
                "example2_fr": "",
                "example2_zh": "",
                "example2_en": "",
                "masc_singular": "chien",
                "masc_plural": "chiens",
                "fem_singular": "0",
                "fem_plural": "0",
                "initial_familiarity": 1,
                "source_excel_file": "animals.xlsx",
                "source_sheet_name": "Animals",
                "source_row_number": 3,
                "media_assets": [],
            },
        ],
    }


def test_server_dashboard_summarizes_runtime_library_users_sync_and_validation(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    with client:
        build_response = client.post("/api/library/build", json=_build_payload(tmp_path))
        create_response = client.post(
            "/api/admin/users",
            json={
                "username": "marie",
                "display_name": "Marie Curie",
                "password": "Secur3Pass!",
            },
        )
        login_response = client.post(
            "/api/auth/login",
            json={
                "username": "marie",
                "password": "Secur3Pass!",
                "device_id": "iphone-13",
                "device_name": "Marie's iPhone",
                "platform": "ios",
            },
        )

        assert build_response.status_code == 201
        assert create_response.status_code == 201
        assert login_response.status_code == 200
        session_credential = login_response.json()["session_token"]

        sync_response = client.post(
            "/api/sync/push",
            headers={"Authorization": f"Bearer {session_credential}"},
            json={
                "device_id": "iphone-13",
                "last_sync_at": None,
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "chat_fr",
                            "familiarity": 8,
                            "is_mastered": False,
                            "is_deleted_global": False,
                            "last_studied_at": "2026-05-12T10:00:00+00:00",
                            "updated_at": "2026-05-12T10:00:00+00:00",
                        }
                    ]
                },
            },
        )
        assert sync_response.status_code == 200

        _insert_validation_issue(tmp_path / "server.sqlite")

        response = client.get("/api/server/dashboard")

    assert response.status_code == 200
    payload = response.json()
    build_payload = build_response.json()
    assert payload["server"]["status"] == "ok"
    assert payload["server"]["local_url"] == "http://localhost:19016"
    assert payload["server"]["mdns_status"] == "disabled"
    assert payload["server"]["lan_url"] is not None
    assert payload["server"]["runtime_limits"]["max_upload_file_count"] == 50
    assert payload["server"]["runtime_limits"]["rate_limit_max_buckets"] == 10000
    assert payload["library"] == {
        "has_active_library": True,
        "library_version": build_payload["version"],
        "last_build_time": build_payload["manifest"]["created_at"],
        "group_count": 1,
        "card_count": 2,
        "media_count": 1,
        "bundle_status": "available",
    }
    assert payload["users"] == {
        "user_count": 1,
        "active_device_count": 1,
        "active_device_limit": 3,
    }
    assert payload["sync"]["last_sync_time"] is not None
    assert payload["validation"]["latest_status"] == "failed"
    assert payload["validation"]["error_count"] == 1
    assert payload["validation"]["recent_issues"][0]["issue_type"] == "missing_required_column"
    assert payload["validation"]["recent_issues"][0]["excel_file"] == "animals.xlsx"


def test_server_dashboard_empty_runtime_returns_zero_counts(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    with client:
        response = client.get("/api/server/dashboard")

    assert response.status_code == 200
    payload = response.json()
    assert payload["library"]["has_active_library"] is False
    assert payload["library"]["library_version"] == "not_built"
    assert payload["library"]["group_count"] == 0
    assert payload["library"]["card_count"] == 0
    assert payload["library"]["media_count"] == 0
    assert payload["users"]["user_count"] == 0
    assert payload["users"]["active_device_count"] == 0
    assert payload["sync"]["last_sync_time"] is None
    assert payload["validation"]["recent_issues"] == []


def test_server_dashboard_reports_missing_bundle_without_hiding_active_version(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    with client:
        build_response = client.post("/api/library/build", json=_build_payload(tmp_path))
        assert build_response.status_code == 201
        bundle_relative_path = build_response.json()["bundle_path"]
        (tmp_path / bundle_relative_path).unlink()

        response = client.get("/api/server/dashboard")

    assert response.status_code == 200
    payload = response.json()
    assert payload["library"]["has_active_library"] is True
    assert payload["library"]["library_version"] == build_response.json()["version"]
    assert payload["library"]["bundle_status"] == "missing"


def test_server_logs_endpoint_reads_runtime_logs_and_separate_installer_summaries(
    tmp_path,
    monkeypatch,
):
    installer_log_dir = tmp_path / "project-installer-logs"
    installer_log_dir.mkdir()
    installer_log = installer_log_dir / "install_env_20260512_101010_abcd1234.log"
    installer_log.write_text("[FAILED]\nFailed step: npm install failed\n", encoding="utf-8")

    runtime_log_dir = tmp_path / "logs"
    runtime_log_dir.mkdir()
    server_log = runtime_log_dir / "server.log"
    server_log.write_text(
        "\n".join(
            [
                "2026-05-12T10:00:00+0000 INFO [backend.app.main] Server started",
                "2026-05-12T10:01:00+0000 ERROR [backend.app.main] Bearer secret-token leaked",
            ]
        ),
        encoding="utf-8",
    )

    client = _client(tmp_path, monkeypatch, installer_log_dir=installer_log_dir)

    with client:
        response = client.get("/api/server/logs")

    assert response.status_code == 200
    payload = response.json()
    assert payload["server_log_path"] == str(server_log)
    assert payload["installer_log_directory"] == str(installer_log_dir)
    messages = [entry["message"] for entry in payload["entries"]]
    assert "Server started" in messages
    assert "Bearer [redacted] leaked" in messages
    redacted_entry = next(
        entry for entry in payload["entries"] if entry["message"] == "Bearer [redacted] leaked"
    )
    assert redacted_entry["level"] == "ERROR"
    assert payload["installer_logs"][0]["file_name"] == installer_log.name
    assert payload["installer_logs"][0]["path"] == str(installer_log)
    assert payload["installer_logs"][0]["size_bytes"] == installer_log.stat().st_size
    assert payload["installer_logs"][0]["modified_at"]


def test_w01_p0_sec_004_log_tail_redacts_sensitive_headers_and_payloads(
    tmp_path,
    monkeypatch,
):
    runtime_log_dir = tmp_path / "logs"
    runtime_log_dir.mkdir()
    server_log = runtime_log_dir / "server.log"
    server_log.write_text(
        "\n".join(
            [
                (
                    "2026-05-12T10:02:00+0000 WARNING [backend.app.main] "
                    "Authorization: Bearer raw-bearer-token "
                    "Cookie: sessionid=raw-cookie; csrftoken=raw-cookie-csrf "
                    "password: raw-password session_token=\"raw-session\" "
                    "csrf_token=raw-csrf token=raw-generic-token"
                ),
                (
                    "2026-05-12T10:03:00+0000 ERROR [backend.app.main] "
                    "{\"password\":\"json-password\",\"token\":\"json-token\"}"
                ),
            ]
        ),
        encoding="utf-8",
    )
    client = _client(tmp_path, monkeypatch)

    with client:
        response = client.get("/api/server/logs")

    assert response.status_code == 200
    payload_text = response.text
    for secret in (
        "raw-bearer-token",
        "raw-cookie",
        "raw-cookie-csrf",
        "raw-password",
        "raw-session",
        "raw-csrf",
        "raw-generic-token",
        "json-password",
        "json-token",
    ):
        assert secret not in payload_text
    messages = [entry["message"] for entry in response.json()["entries"]]
    assert any("[redacted]" in message for message in messages)


def test_w01_p0_sec_004_auth_and_sync_failures_do_not_log_sensitive_inputs(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    bad_secret = "DoNotLogPass9!"
    raw_sync_credential = "raw-sync-token-should-not-log"

    with client:
        client.post(
            "/api/auth/register",
            json={
                "username": "marie",
                "display_name": "Marie Curie",
                "password": "Secur3Pass!",
                "device_id": "iphone-13",
                "device_name": "Marie's iPhone",
                "platform": "ios",
            },
        )
        login_failure = client.post(
            "/api/auth/login",
            json={
                "username": "marie",
                "password": bad_secret,
                "device_id": "iphone-13",
                "device_name": "Marie's iPhone",
                "platform": "ios",
            },
        )
        sync_failure = client.post(
            "/api/sync/push",
            headers={"Authorization": f"Bearer {raw_sync_credential}"},
            json={
                "device_id": "iphone-13",
                "last_sync_at": None,
                "changes": {"user_card_state": []},
            },
        )
        logs_response = client.get("/api/server/logs")

    assert login_failure.status_code == 401
    assert sync_failure.status_code == 401
    combined_response_text = login_failure.text + sync_failure.text + logs_response.text
    assert bad_secret not in combined_response_text
    assert raw_sync_credential not in combined_response_text

    server_log_text = (tmp_path / "logs" / "server.log").read_text(encoding="utf-8")
    assert "POST /api/auth/login 401" in server_log_text
    assert "POST /api/sync/push 401" in server_log_text
    assert bad_secret not in server_log_text
    assert raw_sync_credential not in server_log_text
    assert "Authorization" not in server_log_text


def test_request_logging_writes_api_failures_to_runtime_log(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    with client:
        response = client.post("/api/not-yet-implemented")

    assert response.status_code == 404
    server_log = tmp_path / "logs" / "server.log"
    log_text = server_log.read_text(encoding="utf-8")
    assert "POST /api/not-yet-implemented 404" in log_text
    assert "Authorization" not in log_text
    assert "session_token" not in log_text


def test_request_logging_includes_security_boundary_rejections(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch, client_address=("192.168.1.41", 54000))

    with client:
        response = client.get("/api/server/dashboard", headers={"host": "192.168.1.40"})

    assert response.status_code == 403
    log_text = (tmp_path / "logs" / "server.log").read_text(encoding="utf-8")
    assert "GET /api/server/dashboard 403" in log_text


def _insert_validation_issue(database_path: Path) -> None:
    connection = connect_database(database_path)
    try:
        connection.execute(
            """
            INSERT INTO validation_runs (
                id,
                status,
                error_count,
                warning_count,
                info_count,
                started_at,
                finished_at
            )
            VALUES (
                'validation_w16',
                'failed',
                1,
                0,
                0,
                '2026-05-12T10:04:00+00:00',
                '2026-05-12T10:04:01+00:00'
            )
            """
        )
        connection.execute(
            """
            INSERT INTO validation_issues (
                id,
                validation_run_id,
                severity,
                issue_type,
                message,
                excel_file,
                sheet_name,
                row_number,
                card_key,
                field_name,
                suggested_fix
            )
            VALUES (
                'issue_w16',
                'validation_w16',
                'error',
                'missing_required_column',
                'Missing required column: gender',
                'animals.xlsx',
                'Animals',
                1,
                NULL,
                'gender',
                'Add the fixed gender column.'
            )
            """
        )
        connection.commit()
    finally:
        connection.close()
