from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app
from backend.app.services.validation_reports import (
    GroupCardLocation,
    SourceCardLocation,
    ValidationIssueInput,
    build_validation_report,
)


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def test_report_flags_global_duplicate_card_keys_with_all_source_locations():
    report = build_validation_report(
        issues=[],
        source_cards=[
            SourceCardLocation(
                card_key="chat_fr",
                excel_file="Animals_A.xlsx",
                sheet_name="Pets",
                row_number=2,
            ),
            SourceCardLocation(
                card_key="chat_fr",
                excel_file="Animals_B.xlsx",
                sheet_name="Common",
                row_number=8,
            ),
        ],
        group_memberships=[],
    )

    assert report.summary.error_count == 2
    assert report.summary.build_allowed is False
    duplicate_issues = [
        issue for issue in report.issues if issue.issue_type == "duplicate_card_key_global"
    ]
    assert len(duplicate_issues) == 2
    assert {issue.excel_file for issue in duplicate_issues} == {
        "Animals_A.xlsx",
        "Animals_B.xlsx",
    }
    assert report.duplicate_card_keys[0].card_key == "chat_fr"
    assert [
        (location.excel_file, location.sheet_name, location.row_number)
        for location in report.duplicate_card_keys[0].locations
    ] == [
        ("Animals_A.xlsx", "Pets", 2),
        ("Animals_B.xlsx", "Common", 8),
    ]


def test_same_source_copied_to_multiple_groups_is_not_global_duplicate():
    report = build_validation_report(
        issues=[],
        source_cards=[
            SourceCardLocation(
                card_key="chat_fr",
                excel_file="Animals.xlsx",
                sheet_name="Pets",
                row_number=2,
            ),
            SourceCardLocation(
                card_key="chat_fr",
                excel_file="Animals.xlsx",
                sheet_name="Pets",
                row_number=2,
            ),
        ],
        group_memberships=[],
    )

    assert report.summary.error_count == 0
    assert report.summary.build_allowed is True
    assert report.duplicate_card_keys == []


def test_report_flags_duplicate_card_key_inside_mobile_group():
    report = build_validation_report(
        issues=[],
        source_cards=[],
        group_memberships=[
            GroupCardLocation(
                group_id="group-food",
                group_name="Daily Food",
                card_key="pain_fr",
                excel_file="Food_A.xlsx",
                sheet_name="Bakery",
                row_number=3,
            ),
            GroupCardLocation(
                group_id="group-food",
                group_name="Daily Food",
                card_key="pain_fr",
                excel_file="Food_B.xlsx",
                sheet_name="Basics",
                row_number=9,
            ),
        ],
    )

    assert report.summary.error_count == 2
    assert report.summary.build_allowed is False
    assert {
        issue.issue_type for issue in report.issues
    } == {"duplicate_card_key_in_group"}
    assert all("Daily Food" in issue.message for issue in report.issues)


def test_validation_report_api_preserves_group_duplicate_boundaries_after_persistence(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/validation/report",
        json={
            "group_memberships": [
                {
                    "group_id": "group-a",
                    "group_name": "Daily Food",
                    "card_key": "pain_fr",
                    "excel_file": "Food_A.xlsx",
                    "sheet_name": "Bakery",
                    "row_number": 3,
                },
                {
                    "group_id": "group-a",
                    "group_name": "Daily Food",
                    "card_key": "pain_fr",
                    "excel_file": "Food_B.xlsx",
                    "sheet_name": "Basics",
                    "row_number": 9,
                },
                {
                    "group_id": "group-b",
                    "group_name": "Review Set",
                    "card_key": "pain_fr",
                    "excel_file": "Review_A.xlsx",
                    "sheet_name": "Bakery",
                    "row_number": 5,
                },
                {
                    "group_id": "group-b",
                    "group_name": "Review Set",
                    "card_key": "pain_fr",
                    "excel_file": "Review_B.xlsx",
                    "sheet_name": "Basics",
                    "row_number": 11,
                },
            ]
        },
    )
    assert response.status_code == 200

    persisted = client.get("/api/validation/report")

    assert persisted.status_code == 200
    duplicate_groups = persisted.json()["duplicate_card_keys"]
    assert [
        (group["group_id"], group["group_name"], len(group["locations"]))
        for group in duplicate_groups
    ] == [
        ("group-a", "Daily Food", 2),
        ("group-b", "Review Set", 2),
    ]

    get_settings.cache_clear()


def test_missing_audio_warning_does_not_block_build():
    report = build_validation_report(
        issues=[
            ValidationIssueInput(
                severity="warning",
                issue_type="missing_audio_warning",
                message="Referenced audio file is missing: chat.mp3",
                excel_file="Animals.xlsx",
                sheet_name="Pets",
                row_number=2,
                card_key="chat_fr",
                field_name="word_audio",
                suggested_fix="Add the exact referenced audio file.",
            )
        ],
        source_cards=[],
        group_memberships=[],
    )

    assert report.summary.error_count == 0
    assert report.summary.warning_count == 1
    assert report.summary.build_allowed is True


def test_validation_report_api_persists_latest_report_and_filters_issues(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/validation/report",
        json={
            "source_cards": [
                {
                    "card_key": "chat_fr",
                    "excel_file": "Animals_A.xlsx",
                    "sheet_name": "Pets",
                    "row_number": 2,
                },
                {
                    "card_key": "chat_fr",
                    "excel_file": "Animals_B.xlsx",
                    "sheet_name": "Common",
                    "row_number": 8,
                },
            ],
            "issues": [
                {
                    "severity": "warning",
                    "issue_type": "missing_audio_warning",
                    "message": "Referenced audio file is missing: chat.mp3",
                    "excel_file": "Animals_A.xlsx",
                    "sheet_name": "Pets",
                    "row_number": 2,
                    "card_key": "chat_fr",
                    "field_name": "word_audio",
                    "suggested_fix": "Add the exact referenced audio file.",
                }
            ],
        },
    )

    assert response.status_code == 200
    assert response.json()["summary"]["error_count"] == 2
    assert response.json()["summary"]["warning_count"] == 1
    assert response.json()["summary"]["build_allowed"] is False

    filtered = client.get("/api/validation/report?severity=error&card_key=chat_fr")

    assert filtered.status_code == 200
    payload = filtered.json()
    assert payload["summary"]["error_count"] == 2
    assert payload["filtered_issue_count"] == 2
    assert {issue["issue_type"] for issue in payload["issues"]} == {
        "duplicate_card_key_global"
    }
    assert {issue["excel_file"] for issue in payload["issues"]} == {
        "Animals_A.xlsx",
        "Animals_B.xlsx",
    }

    warning_only = client.get("/api/validation/report?severity=warning")
    assert warning_only.status_code == 200
    warning_payload = warning_only.json()
    assert warning_payload["filtered_issue_count"] == 1
    assert warning_payload["issues"][0]["issue_type"] == "missing_audio_warning"
    assert warning_payload["summary"]["error_count"] == 2
    assert warning_payload["summary"]["build_allowed"] is False

    get_settings.cache_clear()


def test_validation_report_api_rejects_unknown_import_plan_id(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/validation/report",
        json={
            "import_plan_id": "missing-plan",
            "issues": [
                {
                    "severity": "warning",
                    "issue_type": "missing_audio_warning",
                    "message": "Referenced audio file is missing: chat.mp3",
                    "excel_file": "Animals.xlsx",
                    "sheet_name": "Pets",
                    "row_number": 2,
                    "card_key": "chat_fr",
                    "field_name": "word_audio",
                    "suggested_fix": "Add the exact referenced audio file.",
                }
            ],
        },
    )

    assert response.status_code == 400
    assert response.json()["detail"] == "import_plan_id does not exist: missing-plan"

    get_settings.cache_clear()


def test_validation_report_accepts_import_plan_created_by_api(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    plan_response = client.post(
        "/api/import-plans",
        json={
            "plan_name": "Validation Plan",
            "payload": {
                "source_excel_files": [
                    {
                        "file_id": "excel-1",
                        "file_name": "Animals.xlsx",
                        "sheet_count": 1,
                    }
                ],
                "source_sheets": [
                    {
                        "sheet_id": "sheet-animals",
                        "excel_file_name": "Animals.xlsx",
                        "sheet_name": "Pets",
                        "row_count": 1,
                    }
                ],
                "mobile_groups": [
                    {
                        "group_id": "group-animals",
                        "group_name": "Animals",
                        "sort_order": 1,
                        "sheets": [
                            {
                                "sheet_id": "sheet-animals",
                                "excel_file_name": "Animals.xlsx",
                                "sheet_name": "Pets",
                                "sheet_order": 1,
                                "row_count": 1,
                            }
                        ],
                    }
                ],
                "validation_summary": {
                    "error_count": 0,
                    "warning_count": 0,
                    "info_count": 0,
                },
            },
        },
    )
    assert plan_response.status_code == 201

    response = client.post(
        "/api/validation/report",
        json={
            "import_plan_id": plan_response.json()["plan_id"],
            "issues": [
                {
                    "severity": "warning",
                    "issue_type": "missing_image_warning",
                    "message": "Referenced image file is missing: chat.jpg",
                    "excel_file": "Animals.xlsx",
                    "sheet_name": "Pets",
                    "row_number": 2,
                    "card_key": "chat_fr",
                    "field_name": "image1",
                    "suggested_fix": "Add the exact referenced image file.",
                }
            ],
        },
    )

    assert response.status_code == 200
    assert response.json()["summary"]["warning_count"] == 1

    get_settings.cache_clear()


def test_validation_report_export_uses_current_filters(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    client.post(
        "/api/validation/report",
        json={
            "issues": [
                {
                    "severity": "error",
                    "issue_type": "invalid_gender",
                    "message": "gender must be one of: m, f, mf.",
                    "excel_file": "Animals.xlsx",
                    "sheet_name": "Pets",
                    "row_number": 2,
                    "card_key": "chat_fr",
                    "field_name": "gender",
                    "suggested_fix": "Set gender to m, f, or mf.",
                },
                {
                    "severity": "warning",
                    "issue_type": "missing_audio_warning",
                    "message": "Referenced audio file is missing: chat.mp3",
                    "excel_file": "Animals.xlsx",
                    "sheet_name": "Pets",
                    "row_number": 2,
                    "card_key": "chat_fr",
                    "field_name": "word_audio",
                    "suggested_fix": "Add the exact referenced audio file.",
                },
            ],
        },
    )

    response = client.get("/api/validation/report/export?severity=warning")

    assert response.status_code == 200
    assert response.headers["content-type"].startswith("text/csv")
    csv_text = response.text
    assert (
        "severity,issue_type,message,excel_file,sheet_name,row_number,"
        "card_key,group_id,group_name,field_name,suggested_fix"
    ) in csv_text
    assert "missing_audio_warning" in csv_text
    assert "invalid_gender" not in csv_text

    get_settings.cache_clear()
