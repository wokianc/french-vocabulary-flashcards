from __future__ import annotations

from io import BytesIO
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from openpyxl import load_workbook

from backend.app.config import get_settings
from backend.app.main import create_app


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _card(card_key: str, french_word: str, *, source_row_number: int) -> dict:
    return {
        "card_key": card_key,
        "french_word": french_word,
        "gender": "m",
        "zh_translation": f"{french_word}-zh",
        "en_translation": f"{french_word}-en",
        "concept_explanation": f"{french_word} explanation",
        "example1_fr": f"Un {french_word}.",
        "example1_zh": f"{french_word} 例句一",
        "example1_en": f"{french_word} example one",
        "example2_fr": f"Deux {french_word}s.",
        "example2_zh": f"{french_word} 例句二",
        "example2_en": f"{french_word} example two",
        "masc_singular": french_word,
        "masc_plural": f"{french_word}s",
        "fem_singular": "0",
        "fem_plural": "0",
        "initial_familiarity": 2,
        "source_excel_file": "animals.xlsx",
        "source_sheet_name": "Animals",
        "source_row_number": source_row_number,
        "media_assets": [
            {
                "asset_type": "image",
                "asset_role": "image",
                "asset_index": 1,
                "original_filename": f"{card_key}.jpg",
                "relative_path": f"{card_key}.jpg",
                "source_path": f"uploads/resources/missing/{card_key}.jpg",
                "mime_type": "image/jpeg",
            },
            {
                "asset_type": "audio",
                "asset_role": "word_audio",
                "asset_index": 0,
                "original_filename": f"{card_key}.mp3",
                "relative_path": f"{card_key}.mp3",
                "source_path": f"uploads/resources/missing/{card_key}.mp3",
                "mime_type": "audio/mpeg",
            },
        ],
    }


def _build_payload(*, group_name: str = "Animals") -> dict:
    return {
        "library_id": "default",
        "library_name": "Default French Library",
        "validation_error_count": 0,
        "validation_warning_count": 2,
        "validation_info_count": 0,
        "groups": [
            {
                "group_id": "animals",
                "name": group_name,
                "sort_order": 1,
                "card_keys": ["chat_fr", "chien_fr"],
            },
            {
                "group_id": "review",
                "name": group_name,
                "sort_order": 2,
                "card_keys": ["chat_fr"],
            },
        ],
        "cards": [
            _card("chat_fr", "chat", source_row_number=2),
            _card("chien_fr", "chien", source_row_number=3),
        ],
    }


def test_final_library_excel_export_requires_active_library(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    with client:
        response = client.get("/api/library/final-library.xlsx")

    assert response.status_code == 404
    assert response.json()["detail"] == "No active library version"

    get_settings.cache_clear()

def test_final_library_excel_export_contains_group_sheets_and_fixed_schema(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    with client:
        build_response = client.post("/api/library/build", json=_build_payload())
        export_response = client.get("/api/library/final-library.xlsx")

    assert build_response.status_code == 201
    assert export_response.status_code == 200
    assert export_response.headers["content-type"].startswith(
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    )
    assert export_response.headers["x-library-version"] == build_response.json()["version"]
    assert "attachment" in export_response.headers["content-disposition"]
    assert export_response.content.startswith(b"PK")

    workbook = load_workbook(BytesIO(export_response.content), read_only=True, data_only=True)
    try:
        assert workbook.sheetnames == ["ExportSummary", "Animals", "Animals_2"]
        summary = workbook["ExportSummary"]
        assert summary["B2"].value == "Final Library Excel"
        assert summary["B5"].value == build_response.json()["version"]

        animals = workbook["Animals"]
        header = [cell.value for cell in next(animals.iter_rows(min_row=1, max_row=1))]
        assert header == [
            "card_key",
            "french_word",
            "gender",
            "zh_translation",
            "en_translation",
            "concept_explanation",
            "example1_fr",
            "example1_zh",
            "example1_en",
            "example2_fr",
            "example2_zh",
            "example2_en",
            "image1",
            "image2",
            "image3",
            "image4",
            "word_audio",
            "example1_audio",
            "example2_audio",
            "masc_singular",
            "masc_plural",
            "fem_singular",
            "fem_plural",
            "initial_familiarity",
            "source_excel_file",
            "source_sheet_name",
            "source_row_number",
        ]
        assert "familiarity" not in header
        assert "mastered" not in header
        assert "deleted" not in header

        rows = list(animals.iter_rows(min_row=2, values_only=True))
        assert rows[0] == (
            "chat_fr",
            "chat",
            "m",
            "chat-zh",
            "chat-en",
            "chat explanation",
            "Un chat.",
            "chat 例句一",
            "chat example one",
            "Deux chats.",
            "chat 例句二",
            "chat example two",
            "chat_fr.jpg",
            None,
            None,
            None,
            "chat_fr.mp3",
            None,
            None,
            "chat",
            "chats",
            "0",
            "0",
            2,
            "animals.xlsx",
            "Animals",
            2,
        )
        assert rows[1][0] == "chien_fr"

        review_rows = list(workbook["Animals_2"].iter_rows(min_row=2, values_only=True))
        assert [row[0] for row in review_rows] == ["chat_fr"]
    finally:
        workbook.close()

    get_settings.cache_clear()
