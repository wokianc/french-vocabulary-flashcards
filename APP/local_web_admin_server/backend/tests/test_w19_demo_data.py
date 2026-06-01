from __future__ import annotations

import hashlib
import json
import sqlite3
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.importers.excel_parser import parse_excel_workbooks
from backend.app.main import create_app
from backend.tests.fixtures.w19_demo_data import (
    build_request_for_plan,
    create_w19_demo_dataset,
    validation_report_for_plan,
)


@pytest.fixture(autouse=True)
def clear_settings_cache_after_test():
    yield
    get_settings.cache_clear()


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _register_headers(client: TestClient, *, device_id: str = "w19-device-1") -> dict[str, str]:
    response = client.post(
        "/api/auth/register",
        json={
            "username": "w19-learner",
            "display_name": "W19 Learner",
            "password": "Secur3Pass!",
            "device_id": device_id,
            "device_name": f"{device_id} iPhone",
            "platform": "ios",
        },
    )
    assert response.status_code == 201
    return {"Authorization": f"Bearer {response.json()['session_token']}"}


def _login_device(client: TestClient, device_id: str):
    return client.post(
        "/api/auth/login",
        json={
            "username": "w19-learner",
            "password": "Secur3Pass!",
            "device_id": device_id,
            "device_name": f"{device_id} iPhone",
            "platform": "ios",
        },
    )


def test_w19_demo_dataset_materializes_required_excel_media_and_plan_cases(tmp_path):
    dataset = create_w19_demo_dataset(tmp_path)
    parsed_workbooks = parse_excel_workbooks(dataset.excel_paths)

    assert [path.name for path in dataset.excel_paths] == [
        "French_Nouns_A.xlsx",
        "French_Nouns_B.xlsx",
    ]
    assert [len(workbook.sheets) for workbook in parsed_workbooks] == [2, 2]
    assert all(sheet.row_count >= 2 for workbook in parsed_workbooks for sheet in workbook.sheets)

    genders = {
        card.gender
        for workbook in parsed_workbooks
        for sheet in workbook.sheets
        for card in sheet.cards
    }
    assert {"m", "f", "mf"}.issubset(genders)

    chat_sources = {
        (card.source_excel_file, card.source_sheet_name, card.source_row_number)
        for workbook in parsed_workbooks
        for sheet in workbook.sheets
        for card in sheet.cards
        if card.card_key == "chat_fr"
    }
    assert chat_sources == {
        ("French_Nouns_A.xlsx", "Animals", 2),
        ("French_Nouns_B.xlsx", "Review", 2),
    }

    reused_in_fixed_plan = [
        group.group_id
        for group in dataset.fixed_import_plan.groups
        if dataset.reused_sheet_id in group.sheet_ids
    ]
    assert reused_in_fixed_plan == ["group-animals", "group-review"]
    assert {path.name for path in dataset.existing_media_paths} >= {
        "chat.jpg",
        "chat.mp3",
        "maison.jpg",
        "maison.mp3",
    }
    assert dataset.missing_media_filenames == (
        "missing_chat_ex1.mp3",
        "missing_pain.jpg",
    )


def test_w19_demo_plan_reports_duplicates_then_fixed_plan_builds(tmp_path, monkeypatch):
    dataset = create_w19_demo_dataset(tmp_path)
    parsed_workbooks = parse_excel_workbooks(dataset.excel_paths)

    broken_report = validation_report_for_plan(
        dataset,
        parsed_workbooks,
        dataset.broken_import_plan,
    )
    assert broken_report.summary.build_allowed is False
    assert {
        duplicate.issue_type
        for duplicate in broken_report.duplicate_card_keys
    } == {"duplicate_card_key_global", "duplicate_card_key_in_group"}

    fixed_report = validation_report_for_plan(
        dataset,
        parsed_workbooks,
        dataset.fixed_import_plan,
    )
    assert fixed_report.summary.build_allowed is True
    assert fixed_report.summary.warning_count == 2
    fixed_issue_types = {issue.issue_type for issue in fixed_report.issues}
    assert fixed_issue_types == {"missing_image_warning", "missing_audio_warning"}

    build_request = build_request_for_plan(
        dataset,
        parsed_workbooks,
        dataset.fixed_import_plan,
        fixed_report,
    )
    client = _client(tmp_path, monkeypatch)

    with client:
        response = client.post("/api/library/build", json=build_request.model_dump(mode="json"))

    assert response.status_code == 201
    payload = response.json()
    assert payload["manifest"]["group_count"] == 3
    assert payload["manifest"]["card_count"] == 6
    assert {warning["issue_type"] for warning in payload["warnings"]} == {
        "missing_image_warning",
        "missing_audio_warning",
    }

    content_path = tmp_path / "w19-content.sqlite"
    with ZipFile(tmp_path / payload["bundle_path"]) as archive:
        content_path.write_bytes(archive.read("content.sqlite"))

    connection = sqlite3.connect(content_path)
    try:
        memberships = connection.execute(
            """
            SELECT mobile_group_id, card_key
            FROM card_group_memberships
            WHERE card_key = 'chat_fr'
            ORDER BY mobile_group_id
            """
        ).fetchall()
        missing_media = connection.execute(
            """
            SELECT asset_role, original_filename, is_missing
            FROM media_assets
            WHERE is_missing = 1
            ORDER BY original_filename
            """
        ).fetchall()
    finally:
        connection.close()

    assert memberships == [
        ("group-animals", "chat_fr"),
        ("group-review", "chat_fr"),
    ]
    assert missing_media == [
        ("example1_audio", "missing_chat_ex1.mp3", 1),
        ("image", "missing_pain.jpg", 1),
    ]


def test_w01_p0_lib_001_w19_fixed_build_exposes_active_readable_bundle(
    tmp_path,
    monkeypatch,
):
    dataset = create_w19_demo_dataset(tmp_path)
    parsed_workbooks = parse_excel_workbooks(dataset.excel_paths)
    fixed_report = validation_report_for_plan(
        dataset,
        parsed_workbooks,
        dataset.fixed_import_plan,
    )
    build_request = build_request_for_plan(
        dataset,
        parsed_workbooks,
        dataset.fixed_import_plan,
        fixed_report,
    )
    client = _client(tmp_path, monkeypatch)

    with client:
        build_response = client.post(
            "/api/library/build",
            json=build_request.model_dump(mode="json"),
        )
        headers = _register_headers(client, device_id="w01-lib-device")
        version_response = client.get("/api/mobile/library/version", headers=headers)
        manifest_response = client.get("/api/mobile/library/manifest", headers=headers)
        bundle_response = client.get("/api/mobile/library/bundle", headers=headers)

    assert build_response.status_code == 201
    payload = build_response.json()
    assert payload["manifest"]["group_count"] == 3
    assert payload["manifest"]["card_count"] == 6
    assert payload["manifest"]["asset_count"] == 22

    assert version_response.status_code == 200
    assert version_response.json() == {
        "has_active_library": True,
        "library_id": "w19-demo",
        "library_version": payload["version"],
        "bundle_sha256": payload["bundle_sha256"],
    }
    assert manifest_response.status_code == 200
    mobile_manifest = manifest_response.json()
    assert mobile_manifest["library_id"] == "w19-demo"
    assert mobile_manifest["library_version"] == payload["version"]
    assert mobile_manifest["group_count"] == 3
    assert mobile_manifest["card_count"] == 6
    assert mobile_manifest["asset_count"] == 22
    assert mobile_manifest["bundle_url"] == "/api/mobile/library/bundle"

    assert bundle_response.status_code == 200
    assert bundle_response.headers["x-library-version"] == payload["version"]
    assert bundle_response.headers["x-bundle-sha256"] == payload["bundle_sha256"]
    assert hashlib.sha256(bundle_response.content).hexdigest() == payload["bundle_sha256"]

    with ZipFile(BytesIO(bundle_response.content)) as archive:
        names = set(archive.namelist())
        assert {"manifest.json", "content.sqlite"}.issubset(names)
        assert {"assets/images/chat.jpg", "assets/audio/chat.mp3"}.issubset(names)
        assert "assets/audio/missing_chat_ex1.mp3" not in names
        assert "assets/images/missing_pain.jpg" not in names
        archived_manifest = json.loads(archive.read("manifest.json").decode("utf-8"))
        assert archived_manifest["library_id"] == "w19-demo"
        assert archived_manifest["group_count"] == 3
        assert archived_manifest["card_count"] == 6
        assert archived_manifest["asset_count"] == 22
        content_path = tmp_path / "w01-p0-lib-001-content.sqlite"
        content_path.write_bytes(archive.read("content.sqlite"))

    connection = sqlite3.connect(content_path)
    try:
        assert connection.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
        counts = connection.execute(
            """
            SELECT
                (SELECT COUNT(*) FROM mobile_groups),
                (SELECT COUNT(*) FROM cards),
                (SELECT COUNT(*) FROM card_group_memberships),
                (SELECT COUNT(*) FROM media_assets),
                (SELECT COUNT(*) FROM media_assets WHERE is_missing = 1)
            """
        ).fetchone()
        groups = connection.execute(
            "SELECT id, name, sort_order FROM mobile_groups ORDER BY sort_order"
        ).fetchall()
        card_keys = connection.execute(
            "SELECT card_key FROM cards ORDER BY card_key"
        ).fetchall()
        missing_media = connection.execute(
            """
            SELECT asset_role, original_filename, is_missing
            FROM media_assets
            WHERE is_missing = 1
            ORDER BY original_filename
            """
        ).fetchall()
    finally:
        connection.close()

    assert counts == (3, 6, 8, 24, 2)
    assert groups == [
        ("group-animals", "Animals", 1),
        ("group-review", "Review", 2),
        ("group-home", "Home", 3),
    ]
    assert [row[0] for row in card_keys] == [
        "artiste_fr",
        "chat_fr",
        "chienne_fr",
        "livre_fr",
        "maison_fr",
        "pain_fr",
    ]
    assert missing_media == [
        ("example1_audio", "missing_chat_ex1.mp3", 1),
        ("image", "missing_pain.jpg", 1),
    ]


def test_w19_demo_library_supports_device_limit_and_latest_wins_sync(
    tmp_path,
    monkeypatch,
):
    dataset = create_w19_demo_dataset(tmp_path)
    parsed_workbooks = parse_excel_workbooks(dataset.excel_paths)
    fixed_report = validation_report_for_plan(
        dataset,
        parsed_workbooks,
        dataset.fixed_import_plan,
    )
    build_request = build_request_for_plan(
        dataset,
        parsed_workbooks,
        dataset.fixed_import_plan,
        fixed_report,
    )
    client = _client(tmp_path, monkeypatch)

    with client:
        build_response = client.post(
            "/api/library/build",
            json=build_request.model_dump(mode="json"),
        )
        headers = _register_headers(client)
        for index in (2, 3):
            assert _login_device(client, f"w19-device-{index}").status_code == 200
        fourth_device = _login_device(client, "w19-device-4")

        newer_push = client.post(
            "/api/sync/push",
            headers=headers,
            json={
                "device_id": "w19-device-1",
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "chat_fr",
                            "familiarity": 9,
                            "is_mastered": False,
                            "updated_at": "2026-05-12T12:00:00+00:00",
                        }
                    ]
                },
            },
        )
        stale_push = client.post(
            "/api/sync/push",
            headers=headers,
            json={
                "device_id": "w19-device-1",
                "changes": {
                    "user_card_state": [
                        {
                            "card_key": "chat_fr",
                            "familiarity": 2,
                            "is_mastered": False,
                            "updated_at": "2026-05-12T11:00:00+00:00",
                        }
                    ]
                },
            },
        )
        pull_response = client.get(
            "/api/sync/pull",
            headers=headers,
            params={"since": "2026-05-12T10:00:00+00:00"},
        )

    assert build_response.status_code == 201
    assert fourth_device.status_code == 403
    assert fourth_device.json()["detail"] == "Active device limit exceeded"
    assert newer_push.status_code == 200
    assert newer_push.json()["accepted_count"] == 1
    assert stale_push.status_code == 200
    assert stale_push.json()["accepted_count"] == 0
    assert stale_push.json()["ignored_count"] == 1
    assert pull_response.status_code == 200
    assert pull_response.json()["changes"]["user_card_state"][0]["familiarity"] == 9
