from __future__ import annotations

import sqlite3
from io import BytesIO
from pathlib import Path
from zipfile import ZipFile

import pytest
from fastapi.testclient import TestClient
from openpyxl import Workbook

from backend.app.config import get_settings
from backend.app.importers.excel_parser import EXCEL_COLUMNS
from backend.app.main import create_app


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _workbook_bytes(
    sheets: dict[str, list[dict[str, object]]] | None = None,
) -> bytes:
    workbook = Workbook()
    workbook.remove(workbook.active)
    source_sheets = sheets or {
        "Animals": [
            _row(card_key="chat_fr", french_word="chat", gender="m", image1="chat.jpg"),
            _row(card_key="chienne_fr", french_word="chienne", gender="f"),
        ]
    }
    for sheet_name, rows in source_sheets.items():
        worksheet = workbook.create_sheet(sheet_name)
        worksheet.append(list(EXCEL_COLUMNS))
        for row in rows:
            worksheet.append([row.get(column, "") for column in EXCEL_COLUMNS])

    output = BytesIO()
    workbook.save(output)
    return output.getvalue()


def _row(**overrides: object) -> dict[str, object]:
    row: dict[str, object] = {column: "" for column in EXCEL_COLUMNS}
    row.update(
        {
            "zh_translation": "中文",
            "en_translation": "English",
            "concept_explanation": "French noun demo card.",
            "example1_fr": "Un exemple.",
            "example1_zh": "例句",
            "example1_en": "Example.",
            "masc_singular": "0",
            "masc_plural": "0",
            "fem_singular": "0",
            "fem_plural": "0",
            "initial_familiarity": 1,
        }
    )
    row.update(overrides)
    return row


def _upload_workbook(client: TestClient, file_name: str, content: bytes) -> dict:
    response = client.post(
        "/api/import/excel-files",
        files=[
            (
                "files",
                (
                    file_name,
                    content,
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            )
        ],
    )
    assert response.status_code == 200
    return response.json()


def _create_plan(
    client: TestClient,
    *,
    file_name: str = "nouns.xlsx",
    stored_path: str | None = None,
    sheet_names: tuple[str, ...] = ("Animals",),
) -> dict:
    source_sheets = [
        {
            "sheet_id": f"sheet-{index}",
            "excel_file_name": file_name,
            "sheet_name": sheet_name,
            "row_count": 2,
            "validation_status": "parsed",
            **({"stored_path": stored_path} if stored_path else {}),
        }
        for index, sheet_name in enumerate(sheet_names, start=1)
    ]
    response = client.post(
        "/api/import-plans",
        json={
            "plan_name": "Buildable Plan",
            "payload": {
                "source_excel_files": [
                    {
                        "file_id": "excel-1",
                        "file_name": file_name,
                        "sheet_count": len(sheet_names),
                        **({"stored_path": stored_path} if stored_path else {}),
                    }
                ],
                "source_sheets": source_sheets,
                "mobile_groups": [
                    {
                        "group_id": "group-main",
                        "group_name": "Main Group",
                        "sort_order": 1,
                        "sheets": [
                            {
                                "sheet_id": sheet["sheet_id"],
                                "excel_file_name": file_name,
                                "sheet_name": sheet["sheet_name"],
                                "sheet_order": index,
                                "row_count": sheet["row_count"],
                                **({"stored_path": stored_path} if stored_path else {}),
                            }
                            for index, sheet in enumerate(source_sheets, start=1)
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
    assert response.status_code == 201
    return response.json()


def test_library_build_from_import_plan_reparses_uploaded_excel_and_builds_bundle(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    with client:
        _upload_workbook(client, "nouns.xlsx", _workbook_bytes())
        (tmp_path / "media" / "images").mkdir(parents=True)
        (tmp_path / "media" / "images" / "chat.jpg").write_bytes(b"image")
        plan = _create_plan(client)
        validation_response = client.post(
            "/api/validation/report",
            json={
                "import_plan_id": plan["plan_id"],
                "issues": [
                    {
                        "severity": "warning",
                        "issue_type": "missing_audio_warning",
                        "message": "Audio field is empty: word_audio",
                        "excel_file": "nouns.xlsx",
                        "sheet_name": "Animals",
                        "row_number": 2,
                        "card_key": "chat_fr",
                        "field_name": "word_audio",
                        "suggested_fix": "Provide an audio filename if this card should have audio.",
                    }
                ],
            },
        )
        build_response = client.post(
            "/api/library/build-from-import-plan",
            json={"import_plan_id": plan["plan_id"], "library_name": "Built From Plan"},
        )

    assert validation_response.status_code == 200
    assert validation_response.json()["import_plan_id"] == plan["plan_id"]
    assert build_response.status_code == 201
    payload = build_response.json()
    assert payload["library_id"] == "default"
    assert payload["manifest"]["library_name"] == "Built From Plan"
    assert payload["manifest"]["group_count"] == 1
    assert payload["manifest"]["card_count"] == 2
    assert payload["manifest"]["asset_count"] == 1

    bundle_path = tmp_path / payload["bundle_path"]
    with ZipFile(bundle_path) as archive:
        content_path = tmp_path / "content.sqlite"
        content_path.write_bytes(archive.read("content.sqlite"))

    connection = sqlite3.connect(content_path)
    try:
        cards = connection.execute(
            "SELECT card_key, french_word, source_excel_file FROM cards ORDER BY card_key"
        ).fetchall()
        memberships = connection.execute(
            """
            SELECT mobile_group_id, card_key
            FROM card_group_memberships
            ORDER BY card_key
            """
        ).fetchall()
    finally:
        connection.close()

    assert cards == [
        ("chat_fr", "chat", "nouns.xlsx"),
        ("chienne_fr", "chienne", "nouns.xlsx"),
    ]
    assert memberships == [
        ("group-main", "chat_fr"),
        ("group-main", "chienne_fr"),
    ]
    get_settings.cache_clear()


def test_library_build_from_import_plan_rejects_fresh_duplicate_validation_errors(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    duplicate_workbook = _workbook_bytes(
        {
            "Animals": [
                _row(
                    card_key="chat_fr",
                    french_word="chat",
                    gender="m",
                    masc_singular="un chat",
                    masc_plural="des chats",
                )
            ],
            "Review": [
                _row(
                    card_key="chat_fr",
                    french_word="chat",
                    gender="m",
                    masc_singular="un chat",
                    masc_plural="des chats",
                )
            ],
        }
    )

    with client:
        _upload_workbook(client, "nouns.xlsx", duplicate_workbook)
        plan = _create_plan(client, sheet_names=("Animals", "Review"))
        response = client.post(
            "/api/library/build-from-import-plan",
            json={"import_plan_id": plan["plan_id"]},
        )

    assert response.status_code == 409
    assert response.json()["detail"].startswith(
        "Cannot build library while validation errors remain. "
        "Latest validation report has "
    )
    latest_report = client.get("/api/validation/report").json()
    assert latest_report["import_plan_id"] == plan["plan_id"]
    assert latest_report["summary"]["error_count"] > 0
    assert latest_report["duplicate_card_keys"][0]["card_key"] == "chat_fr"
    assert list((tmp_path / "bundles").glob("*.zip")) == []
    get_settings.cache_clear()


def test_library_build_from_import_plan_rejects_missing_uploaded_source_file(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    with client:
        plan = _create_plan(client, file_name="missing.xlsx")
        response = client.post(
            "/api/library/build-from-import-plan",
            json={"import_plan_id": plan["plan_id"]},
        )

    assert response.status_code == 400
    assert response.json()["detail"] == (
        "Source Excel file is not available in uploads: missing.xlsx"
    )
    get_settings.cache_clear()


def test_library_build_from_import_plan_rejects_ambiguous_uploaded_source_file(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    with client:
        first_upload = _upload_workbook(client, "nouns.xlsx", _workbook_bytes())
        _upload_workbook(
            client,
            "nouns.xlsx",
            _workbook_bytes(
                {
                    "Animals": [
                        _row(card_key="maison_fr", french_word="maison", gender="f"),
                    ]
                }
            ),
        )
        ambiguous_plan = _create_plan(client, file_name="nouns.xlsx")
        ambiguous_response = client.post(
            "/api/library/build-from-import-plan",
            json={"import_plan_id": ambiguous_plan["plan_id"]},
        )

        stored_plan = _create_plan(
            client,
            file_name="nouns.xlsx",
            stored_path=first_upload["files"][0]["stored_path"],
        )
        stored_response = client.post(
            "/api/library/build-from-import-plan",
            json={"import_plan_id": stored_plan["plan_id"]},
        )

    assert ambiguous_response.status_code == 400
    assert ambiguous_response.json()["detail"] == (
        "Source Excel file is ambiguous across upload batches: nouns.xlsx. "
        "Add source_excel_files.stored_path to the import plan or re-upload and save a new plan."
    )
    assert stored_response.status_code == 201
    assert stored_response.json()["manifest"]["card_count"] == 2
    get_settings.cache_clear()
