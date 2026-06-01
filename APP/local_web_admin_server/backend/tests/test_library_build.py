from __future__ import annotations

import hashlib
import json
import re
import shutil
import sqlite3
from datetime import UTC, datetime
from pathlib import Path
from zipfile import ZipFile

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.db.connection import connect_database
from backend.app.main import create_app
from backend.app.repositories import UserRepository, UserStateRepository
from backend.app.services import library_build as library_build_module


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _auth_headers(client: TestClient) -> dict[str, str]:
    response = client.post(
        "/api/auth/register",
        json={
            "username": "w12-user",
            "display_name": "W12 User",
            "password": "Secur3Pass!",
            "device_id": "w12-device",
            "device_name": "W12 iPhone",
            "platform": "ios",
        },
    )
    assert response.status_code == 201
    return {"Authorization": f"Bearer {response.json()['session_token']}"}


def _media_file(tmp_path: Path, relative_path: str = "uploads/resources/batch/media/chat.jpg") -> str:
    path = tmp_path / relative_path
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b"fake image bytes")
    return relative_path


def _card(
    card_key: str,
    french_word: str,
    *,
    gender: str = "m",
    source_path: str | None = None,
) -> dict:
    media_assets = []
    if source_path is not None:
        media_assets.append(
            {
                "asset_type": "image",
                "asset_role": "image",
                "asset_index": 1,
                "original_filename": Path(source_path).name,
                "relative_path": Path(source_path).name,
                "source_path": source_path,
                "mime_type": "image/jpeg",
            }
        )

    return {
        "card_key": card_key,
        "french_word": french_word,
        "gender": gender,
        "zh_translation": f"{french_word}-zh",
        "en_translation": f"{french_word}-en",
        "concept_explanation": f"{french_word} explanation",
        "example1_fr": f"Un {french_word}.",
        "example1_zh": f"{french_word} 例句一",
        "example1_en": f"{french_word} example one",
        "example2_fr": "",
        "example2_zh": "",
        "example2_en": "",
        "masc_singular": french_word,
        "masc_plural": f"{french_word}s",
        "fem_singular": "0",
        "fem_plural": "0",
        "initial_familiarity": 2,
        "source_excel_file": "animals.xlsx",
        "source_sheet_name": "Animals",
        "source_row_number": 2,
        "media_assets": media_assets,
    }


def _build_payload(tmp_path: Path, *, source_path: str | None = None) -> dict:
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
            },
            {
                "group_id": "review",
                "name": "Review",
                "sort_order": 2,
                "card_keys": ["chat_fr"],
            },
        ],
        "cards": [
            _card("chat_fr", "chat", source_path=source_path),
            _card("chien_fr", "chien"),
        ],
    }


def test_library_build_creates_manifest_bundle_content_database_and_active_version(
    tmp_path,
    monkeypatch,
):
    media_source = _media_file(tmp_path)
    client = _client(tmp_path, monkeypatch)

    with client:
        response = client.post(
            "/api/library/build",
            json=_build_payload(tmp_path, source_path=media_source),
        )

    assert response.status_code == 201
    payload = response.json()
    manifest = payload["manifest"]
    assert re.fullmatch(r"\d{8}T\d{6}Z_[a-f0-9]{8}", payload["version"])
    assert manifest["library_id"] == "default"
    assert manifest["library_name"] == "Default French Library"
    assert manifest["version"] == payload["version"]
    assert manifest["group_count"] == 2
    assert manifest["card_count"] == 2
    assert manifest["asset_count"] == 1
    assert manifest["bundle_sha256"] == payload["bundle_sha256"]
    assert manifest["bundle_url"] == "/api/library/bundle"

    bundle_path = tmp_path / payload["bundle_path"]
    assert bundle_path.is_file()
    assert hashlib.sha256(bundle_path.read_bytes()).hexdigest() == payload["bundle_sha256"]

    with ZipFile(bundle_path) as archive:
        names = set(archive.namelist())
        assert {"manifest.json", "content.sqlite", "assets/images/chat.jpg"}.issubset(names)
        archived_manifest = json.loads(archive.read("manifest.json").decode("utf-8"))
        assert archived_manifest["version"] == payload["version"]
        content_path = tmp_path / "content.sqlite"
        content_path.write_bytes(archive.read("content.sqlite"))

    content_connection = sqlite3.connect(content_path)
    try:
        content_cards = content_connection.execute(
            "SELECT card_key, french_word, initial_familiarity FROM cards ORDER BY card_key"
        ).fetchall()
        memberships = content_connection.execute(
            """
            SELECT mobile_group_id, card_key
            FROM card_group_memberships
            ORDER BY mobile_group_id, card_key
            """
        ).fetchall()
        media = content_connection.execute(
            "SELECT card_key, asset_type, relative_path, is_missing FROM media_assets"
        ).fetchone()
    finally:
        content_connection.close()

    assert content_cards == [("chat_fr", "chat", 2), ("chien_fr", "chien", 2)]
    assert memberships == [
        ("animals", "chat_fr"),
        ("animals", "chien_fr"),
        ("review", "chat_fr"),
    ]
    assert media == ("chat_fr", "image", "assets/images/chat.jpg", 0)

    database = connect_database(tmp_path / "server.sqlite")
    try:
        active_library = database.execute(
            "SELECT id, active_version_id FROM libraries WHERE id = 'default'"
        ).fetchone()
        version_row = database.execute(
            """
            SELECT version, bundle_sha256, group_count, card_count, asset_count
            FROM library_versions
            WHERE id = ?
            """,
            (active_library["active_version_id"],),
        ).fetchone()
        active_setting = database.execute(
            "SELECT value FROM server_settings WHERE key = 'active_library_id'"
        ).fetchone()
    finally:
        database.close()

    assert version_row["version"] == payload["version"]
    assert version_row["bundle_sha256"] == payload["bundle_sha256"]
    assert version_row["group_count"] == 2
    assert version_row["card_count"] == 2
    assert version_row["asset_count"] == 1
    assert active_setting["value"] == "default"

    get_settings.cache_clear()


def test_library_build_rejects_blocking_validation_errors(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    payload = _build_payload(tmp_path)
    payload["validation_error_count"] = 1

    with client:
        response = client.post("/api/library/build", json=payload)

    assert response.status_code == 409
    assert response.json()["detail"] == "Cannot build library while validation errors remain."
    assert list((tmp_path / "bundles").glob("*.zip")) == []

    get_settings.cache_clear()


def test_library_build_rejects_duplicate_card_key_inside_one_group(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    payload = _build_payload(tmp_path)
    payload["groups"][0]["card_keys"] = ["chat_fr", "chat_fr"]

    with client:
        response = client.post("/api/library/build", json=payload)

    assert response.status_code == 400
    assert "Duplicate card_key in group" in response.json()["detail"]

    get_settings.cache_clear()


def test_w01_p0_lib_002_blocked_builds_preserve_active_library(
    tmp_path,
    monkeypatch,
):
    media_source = _media_file(tmp_path)
    client = _client(tmp_path, monkeypatch)

    with client:
        initial_response = client.post(
            "/api/library/build",
            json=_build_payload(tmp_path, source_path=media_source),
        )
        initial_version = client.get("/api/library/version")
        initial_manifest = client.get("/api/library/manifest")
        initial_bundle = client.get("/api/library/bundle")

    assert initial_response.status_code == 201
    initial_payload = initial_response.json()
    assert initial_version.status_code == 200
    assert initial_manifest.status_code == 200
    assert initial_bundle.status_code == 200
    assert initial_version.json()["library_version"] == initial_payload["version"]
    assert initial_manifest.json()["version"] == initial_payload["version"]
    assert hashlib.sha256(initial_bundle.content).hexdigest() == initial_payload["bundle_sha256"]

    initial_bundle_path = tmp_path / initial_payload["bundle_path"]
    initial_bundle_bytes = initial_bundle.content
    initial_bundle_names = sorted(
        path.relative_to(tmp_path).as_posix()
        for path in (tmp_path / "bundles").glob("*.zip")
    )
    assert initial_bundle_names == [initial_payload["bundle_path"]]

    validation_error_payload = _build_payload(tmp_path, source_path=media_source)
    validation_error_payload["validation_error_count"] = 1

    duplicate_group_payload = _build_payload(tmp_path, source_path=media_source)
    duplicate_group_payload["groups"][0]["card_keys"] = ["chat_fr", "chat_fr"]

    blocked_cases = [
        (
            validation_error_payload,
            409,
            "Cannot build library while validation errors remain.",
        ),
        (
            duplicate_group_payload,
            400,
            "Duplicate card_key in group",
        ),
        (
            _build_payload(tmp_path, source_path="../secret.jpg"),
            400,
            "Media source path cannot escape the server data directory",
        ),
    ]

    with client:
        for payload, expected_status, expected_detail in blocked_cases:
            blocked_response = client.post("/api/library/build", json=payload)
            version_response = client.get("/api/library/version")
            manifest_response = client.get("/api/library/manifest")
            bundle_response = client.get("/api/library/bundle")

            assert blocked_response.status_code == expected_status
            assert expected_detail in blocked_response.json()["detail"]
            assert version_response.json() == initial_version.json()
            assert manifest_response.json()["version"] == initial_payload["version"]
            assert manifest_response.json()["bundle_sha256"] == initial_payload["bundle_sha256"]
            assert bundle_response.status_code == 200
            assert bundle_response.headers["x-library-version"] == initial_payload["version"]
            assert bundle_response.headers["x-bundle-sha256"] == initial_payload["bundle_sha256"]
            assert bundle_response.content == initial_bundle_bytes
            assert initial_bundle_path.read_bytes() == initial_bundle_bytes
            assert sorted(
                path.relative_to(tmp_path).as_posix()
                for path in (tmp_path / "bundles").glob("*.zip")
            ) == initial_bundle_names

    database = connect_database(tmp_path / "server.sqlite")
    try:
        active_library = database.execute(
            "SELECT active_version_id FROM libraries WHERE id = 'default'"
        ).fetchone()
        version_rows = database.execute(
            """
            SELECT id, version, bundle_sha256
            FROM library_versions
            WHERE library_id = 'default'
            """
        ).fetchall()
    finally:
        database.close()

    assert len(version_rows) == 1
    assert active_library["active_version_id"] == version_rows[0]["id"]
    assert version_rows[0]["version"] == initial_payload["version"]
    assert version_rows[0]["bundle_sha256"] == initial_payload["bundle_sha256"]

    get_settings.cache_clear()


def test_library_build_preserves_existing_user_state_when_content_is_rebuilt(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    with client:
        first_response = client.post("/api/library/build", json=_build_payload(tmp_path))
    assert first_response.status_code == 201

    connection = connect_database(tmp_path / "server.sqlite")
    try:
        user = UserRepository(connection).create(
            username="learner",
            display_name="Learner",
            user_id="learner-1",
        )
        UserStateRepository(connection).upsert_card_state(
            user_id=user.id,
            card_key="chat_fr",
            familiarity=8,
            mastered=False,
        )
    finally:
        connection.close()

    second_payload = _build_payload(tmp_path)
    second_payload["cards"][0]["initial_familiarity"] = 1

    with client:
        second_response = client.post("/api/library/build", json=second_payload)
    assert second_response.status_code == 201

    connection = connect_database(tmp_path / "server.sqlite")
    try:
        stored_state = UserStateRepository(connection).get_card_state(
            user_id="learner-1",
            card_key="chat_fr",
        )
        card_row = connection.execute(
            "SELECT initial_familiarity FROM cards WHERE card_key = 'chat_fr'"
        ).fetchone()
    finally:
        connection.close()

    assert stored_state.familiarity == 8
    assert card_row["initial_familiarity"] == 1

    get_settings.cache_clear()


def test_library_build_removes_stale_groups_and_group_specific_user_state(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    with client:
        first_response = client.post("/api/library/build", json=_build_payload(tmp_path))
    assert first_response.status_code == 201

    connection = connect_database(tmp_path / "server.sqlite")
    try:
        user = UserRepository(connection).create(
            username="reviewer",
            display_name="Reviewer",
            user_id="reviewer-1",
        )
        connection.execute(
            """
            INSERT INTO user_group_removals (
                id,
                user_id,
                mobile_group_id,
                card_key,
                removed_at,
                updated_at
            )
            VALUES ('removal-1', ?, 'review', 'chat_fr', '2026-05-12T10:00:00+00:00', '2026-05-12T10:00:00+00:00')
            """,
            (user.id,),
        )
        connection.commit()
    finally:
        connection.close()

    second_payload = _build_payload(tmp_path)
    second_payload["groups"] = [
        {
            "group_id": "animals",
            "name": "Animals",
            "sort_order": 1,
            "card_keys": ["chat_fr"],
        }
    ]

    with client:
        second_response = client.post("/api/library/build", json=second_payload)
    assert second_response.status_code == 201

    connection = connect_database(tmp_path / "server.sqlite")
    try:
        groups = connection.execute(
            "SELECT id FROM mobile_groups WHERE library_id = 'default' ORDER BY id"
        ).fetchall()
        memberships = connection.execute(
            """
            SELECT mobile_group_id, card_key
            FROM card_group_memberships
            ORDER BY mobile_group_id, card_key
            """
        ).fetchall()
        removal_count = connection.execute(
            "SELECT COUNT(*) FROM user_group_removals WHERE mobile_group_id = 'review'"
        ).fetchone()[0]
    finally:
        connection.close()

    assert [row["id"] for row in groups] == ["animals"]
    assert [(row["mobile_group_id"], row["card_key"]) for row in memberships] == [
        ("animals", "chat_fr")
    ]
    assert removal_count == 0

    get_settings.cache_clear()


def test_library_manifest_version_and_bundle_endpoints_expose_active_build(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    with client:
        no_manifest = client.get("/api/library/manifest")
        build_response = client.post("/api/library/build", json=_build_payload(tmp_path))
        version_response = client.get("/api/library/version")
        manifest_response = client.get("/api/library/manifest")
        bundle_response = client.get("/api/library/bundle")

    assert no_manifest.status_code == 404
    assert build_response.status_code == 201
    build_payload = build_response.json()

    assert version_response.status_code == 200
    assert version_response.json() == {
        "has_active_library": True,
        "library_id": "default",
        "library_version": build_payload["version"],
        "bundle_sha256": build_payload["bundle_sha256"],
    }
    assert manifest_response.status_code == 200
    assert manifest_response.json()["bundle_sha256"] == build_payload["bundle_sha256"]
    assert bundle_response.status_code == 200
    assert bundle_response.headers["x-library-version"] == build_payload["version"]
    assert bundle_response.headers["x-bundle-sha256"] == build_payload["bundle_sha256"]
    assert hashlib.sha256(bundle_response.content).hexdigest() == build_payload["bundle_sha256"]

    get_settings.cache_clear()


def test_w01_p1_perf_001_builds_1000_card_library_with_bounded_warnings(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    card_keys = [f"bulk_{index:04d}_fr" for index in range(1000)]
    cards = [
        _card(
            card_key,
            f"mot{index:04d}",
            source_path=(
                f"uploads/resources/missing/missing_{index:04d}.jpg"
                if index % 100 == 0
                else None
            ),
        )
        for index, card_key in enumerate(card_keys)
    ]
    payload = {
        "library_id": "default",
        "library_name": "Bulk French Library",
        "validation_error_count": 0,
        "validation_warning_count": 0,
        "validation_info_count": 0,
        "groups": [
            {
                "group_id": "bulk",
                "name": "Bulk",
                "sort_order": 1,
                "card_keys": card_keys,
            }
        ],
        "cards": cards,
    }

    with client:
        response = client.post("/api/library/build", json=payload)

    assert response.status_code == 201
    build_payload = response.json()
    manifest = build_payload["manifest"]
    assert manifest["card_count"] == 1000
    assert manifest["group_count"] == 1
    assert manifest["asset_count"] == 0
    assert len(build_payload["warnings"]) == 10
    assert {
        warning["issue_type"] for warning in build_payload["warnings"]
    } == {"missing_image_warning"}

    bundle_path = tmp_path / build_payload["bundle_path"]
    with ZipFile(bundle_path) as archive:
        content_path = tmp_path / "bulk-content.sqlite"
        content_path.write_bytes(archive.read("content.sqlite"))

    connection = sqlite3.connect(content_path)
    try:
        assert connection.execute("SELECT COUNT(*) FROM cards").fetchone()[0] == 1000
        assert (
            connection.execute("SELECT COUNT(*) FROM card_group_memberships").fetchone()[0]
            == 1000
        )
        assert connection.execute("SELECT COUNT(*) FROM media_assets").fetchone()[0] == 10
    finally:
        connection.close()

    get_settings.cache_clear()


def test_w01_p1_perf_002_repeated_bundle_access_releases_files_for_cleanup(
    tmp_path,
    monkeypatch,
):
    runtime_dir = tmp_path / "runtime"
    client = _client(runtime_dir, monkeypatch)

    with client:
        build_response = client.post("/api/library/build", json=_build_payload(runtime_dir))
        assert build_response.status_code == 201
        build_payload = build_response.json()
        bundle_path = runtime_dir / build_payload["bundle_path"]

        for _ in range(20):
            version_response = client.get("/api/library/version")
            manifest_response = client.get("/api/library/manifest")
            bundle_response = client.get("/api/library/bundle")

            assert version_response.status_code == 200
            assert manifest_response.status_code == 200
            assert bundle_response.status_code == 200
            assert version_response.json()["library_version"] == build_payload["version"]
            assert manifest_response.json()["bundle_sha256"] == build_payload["bundle_sha256"]
            assert bundle_response.headers["x-bundle-sha256"] == build_payload["bundle_sha256"]
            assert hashlib.sha256(bundle_response.content).hexdigest() == build_payload[
                "bundle_sha256"
            ]

    get_settings.cache_clear()
    bundle_path.unlink()
    shutil.rmtree(runtime_dir / "bundles")
    assert not bundle_path.exists()
    assert not (runtime_dir / "bundles").exists()


def test_health_reports_active_library_version_after_successful_build(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    with client:
        build_response = client.post("/api/library/build", json=_build_payload(tmp_path))
        health_response = client.get("/api/health")

    assert build_response.status_code == 201
    assert health_response.status_code == 200
    assert health_response.json()["library_version"] == build_response.json()["version"]

    get_settings.cache_clear()


def test_library_build_rejects_unsafe_media_source_paths(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    payload = _build_payload(tmp_path, source_path="../secret.jpg")

    with client:
        response = client.post("/api/library/build", json=payload)

    assert response.status_code == 400
    assert "Media source path cannot escape the server data directory" in response.json()["detail"]

    get_settings.cache_clear()


def test_library_build_keeps_missing_media_as_warning_not_blocking(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    payload = _build_payload(tmp_path, source_path="uploads/resources/missing/chat.jpg")

    with client:
        response = client.post("/api/library/build", json=payload)

    assert response.status_code == 201
    payload = response.json()
    assert payload["manifest"]["asset_count"] == 0
    assert payload["warnings"] == [
        {
            "severity": "warning",
            "issue_type": "missing_image_warning",
            "message": "Media file is missing and was recorded as unavailable: chat.jpg",
            "card_key": "chat_fr",
            "field_name": "image",
        }
    ]

    bundle_path = tmp_path / payload["bundle_path"]
    with ZipFile(bundle_path) as archive:
        content_path = tmp_path / "missing-content.sqlite"
        content_path.write_bytes(archive.read("content.sqlite"))

    connection = sqlite3.connect(content_path)
    try:
        media_row = connection.execute(
            "SELECT relative_path, is_missing FROM media_assets WHERE card_key = 'chat_fr'"
        ).fetchone()
    finally:
        connection.close()

    assert media_row == (None, 1)

    get_settings.cache_clear()


def test_library_build_version_changes_for_same_payload_rebuilt_in_same_second(
    tmp_path,
    monkeypatch,
):
    class IncrementingDatetime(datetime):
        call_count = 0

        @classmethod
        def now(cls, tz=None):
            cls.call_count += 1
            return cls(2026, 5, 12, 7, 30, 15, cls.call_count, tzinfo=tz or UTC)

    monkeypatch.setattr(library_build_module, "datetime", IncrementingDatetime)
    client = _client(tmp_path, monkeypatch)

    with client:
        first_response = client.post("/api/library/build", json=_build_payload(tmp_path))
        second_response = client.post("/api/library/build", json=_build_payload(tmp_path))

    assert first_response.status_code == 201
    assert second_response.status_code == 201
    first_payload = first_response.json()
    second_payload = second_response.json()
    assert first_payload["version"].startswith("20260512T073015Z_")
    assert second_payload["version"].startswith("20260512T073015Z_")
    assert second_payload["version"] != first_payload["version"]

    get_settings.cache_clear()


def test_library_build_version_changes_when_media_bytes_change_in_same_second(
    tmp_path,
    monkeypatch,
):
    class ConstantDatetime(datetime):
        @classmethod
        def now(cls, tz=None):
            return cls(2026, 5, 12, 7, 30, 15, tzinfo=tz or UTC)

    monkeypatch.setattr(library_build_module, "datetime", ConstantDatetime)
    media_source = _media_file(tmp_path)
    client = _client(tmp_path, monkeypatch)

    with client:
        first_response = client.post(
            "/api/library/build",
            json=_build_payload(tmp_path, source_path=media_source),
        )
        (tmp_path / media_source).write_bytes(b"changed image bytes")
        second_response = client.post(
            "/api/library/build",
            json=_build_payload(tmp_path, source_path=media_source),
        )

    assert first_response.status_code == 201
    assert second_response.status_code == 201
    first_payload = first_response.json()
    second_payload = second_response.json()
    assert first_payload["version"].startswith("20260512T073015Z_")
    assert second_payload["version"].startswith("20260512T073015Z_")
    assert second_payload["version"] != first_payload["version"]
    assert second_payload["bundle_sha256"] != first_payload["bundle_sha256"]

    get_settings.cache_clear()
