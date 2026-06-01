from __future__ import annotations

import json
import warnings
from io import BytesIO
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

import pytest
from fastapi.testclient import TestClient
from openpyxl import Workbook

from backend.app.config import get_settings
from backend.app.main import create_app


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _workbook_bytes() -> bytes:
    workbook = Workbook()
    first_sheet = workbook.active
    first_sheet.title = "Animals"
    headers = [
        "card_key",
        "french_word",
        "image1",
        "word_audio",
        "example1_audio",
    ]
    first_sheet.append(headers)
    first_sheet.append(["chat_fr", "chat", "images/chat.jpg", "audio/chat.mp3", "missing.mp3"])
    first_sheet.append(["chien_fr", "chien", "", "", ""])

    second_sheet = workbook.create_sheet("Food")
    second_sheet.append(headers)
    second_sheet.append(["pain_fr", "pain", "bread.webp", "", ""])

    output = BytesIO()
    workbook.save(output)
    return output.getvalue()


def _zip_bytes() -> bytes:
    output = BytesIO()
    with ZipFile(output, "w") as archive:
        archive.writestr("images/chat.jpg", b"image")
        archive.writestr("unused.webp", b"unused-image")
        archive.writestr("notes/readme.txt", b"ignore me")
    return output.getvalue()


def _unsafe_zip_bytes() -> bytes:
    output = BytesIO()
    with ZipFile(output, "w") as archive:
        archive.writestr("safe-before-error.mp3", b"audio")
        archive.writestr("../evil.mp3", b"not allowed")
    return output.getvalue()


def _absolute_path_zip_bytes() -> bytes:
    output = BytesIO()
    with ZipFile(output, "w") as archive:
        archive.writestr("audio/chat.mp3", b"new-audio")
        archive.writestr("/absolute/evil.mp3", b"not allowed")
    return output.getvalue()


def _duplicate_member_zip_bytes() -> bytes:
    output = BytesIO()
    with ZipFile(output, "w") as archive:
        archive.writestr("audio/chat.mp3", b"new-audio")
        with warnings.catch_warnings():
            warnings.simplefilter("ignore", UserWarning)
            archive.writestr("audio/chat.mp3", b"duplicate-audio")
    return output.getvalue()


def _high_ratio_zip_bytes() -> bytes:
    output = BytesIO()
    with ZipFile(output, "w", compression=ZIP_DEFLATED) as archive:
        archive.writestr("images/repeated.jpg", b"a" * 4096)
    return output.getvalue()


def test_excel_upload_accepts_multiple_workbooks_and_returns_sheet_counts(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/excel-files",
        files=[
            (
                "files",
                (
                    "nouns-a.xlsx",
                    _workbook_bytes(),
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            ),
            (
                "files",
                (
                    "nouns-b.xlsx",
                    _workbook_bytes(),
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            ),
        ],
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["total_files"] == 2
    assert payload["total_sheets"] == 4
    assert payload["total_rows"] == 6
    assert payload["files"][0]["sheets"][0] == {
        "sheet_name": "Animals",
        "row_count": 2,
        "media_reference_count": 3,
        "card_key_references": [
            {"card_key": "chat_fr", "source_row_number": 2},
            {"card_key": "chien_fr", "source_row_number": 3},
        ],
    }
    assert {
        reference["media_filename"] for reference in payload["media_references"]
    } >= {"images/chat.jpg", "audio/chat.mp3", "missing.mp3"}
    assert (tmp_path / "uploads" / "excel").is_dir()

    get_settings.cache_clear()


def test_w01_p0_imp_002_corrupt_excel_upload_is_isolated_from_previous_success(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    valid_response = client.post(
        "/api/import/excel-files",
        files=[
            (
                "files",
                (
                    "nouns.xlsx",
                    _workbook_bytes(),
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            )
        ],
    )
    assert valid_response.status_code == 200
    assert valid_response.json()["total_sheets"] == 2
    assert valid_response.json()["media_references"]

    corrupt_response = client.post(
        "/api/import/excel-files",
        files=[
            (
                "files",
                (
                    "corrupt.xlsx",
                    b"not an excel workbook",
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            )
        ],
    )

    assert corrupt_response.status_code == 200
    payload = corrupt_response.json()
    assert payload["total_files"] == 1
    assert payload["total_sheets"] == 0
    assert payload["total_rows"] == 0
    assert payload["media_references"] == []
    assert payload["files"][0]["file_name"] == "corrupt.xlsx"
    assert payload["files"][0]["sheets"] == []
    assert payload["files"][0]["stored_path"].endswith("/corrupt.xlsx")
    assert payload["files"][0]["error"].startswith("Workbook could not be parsed:")
    assert "chat_fr" not in json.dumps(payload, ensure_ascii=False)
    assert "audio/chat.mp3" not in json.dumps(payload, ensure_ascii=False)
    assert client.get("/api/health").status_code == 200

    get_settings.cache_clear()


def test_w01_p0_imp_002_legacy_excel_extension_returns_structured_file_error(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/excel-files",
        files=[("files", ("legacy.xls", b"legacy", "application/vnd.ms-excel"))],
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["total_files"] == 1
    assert payload["total_sheets"] == 0
    assert payload["total_rows"] == 0
    assert payload["media_references"] == []
    assert payload["files"] == [
        {
            "file_name": "legacy.xls",
            "stored_path": None,
            "sheets": [],
            "error": "Unsupported Excel extension. Use .xlsx or .xlsm.",
        }
    ]

    get_settings.cache_clear()


def test_resource_upload_accepts_folder_files_and_zip_and_reports_missing_media(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    excel_response = client.post(
        "/api/import/excel-files",
        files=[
            (
                "files",
                (
                    "nouns.xlsx",
                    _workbook_bytes(),
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            )
        ],
    )
    references = excel_response.json()["media_references"]

    response = client.post(
        "/api/import/resources",
        data={"expected_media_references_json": json.dumps(references)},
        files=[
            ("files", ("audio/chat.mp3", b"audio", "audio/mpeg")),
            ("files", ("resources.zip", _zip_bytes(), "application/zip")),
        ],
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["image_count"] == 2
    assert payload["audio_count"] == 1
    assert payload["zip_count"] == 1
    assert payload["ignored_files"] == ["notes/readme.txt"]
    assert [info["media_filename"] for info in payload["unreferenced_media_infos"]] == [
        "unused.webp"
    ]
    assert [warning["media_filename"] for warning in payload["missing_media_warnings"]] == [
        "missing.mp3",
        "bread.webp",
    ]
    assert payload["assets"][0]["relative_path"] == "audio/chat.mp3"
    assert payload["assets"][0]["stored_path"] == "media/audio/audio/chat.mp3"
    assert payload["assets"][0]["sha256"]
    assert (tmp_path / payload["assets"][0]["stored_path"]).is_file()
    assert (tmp_path / "media" / "images" / "images" / "chat.jpg").read_bytes() == b"image"

    get_settings.cache_clear()


def test_resource_upload_rejects_path_traversal(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[("files", ("../secret.mp3", b"audio", "audio/mpeg"))],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == "Uploaded file path cannot contain '..'."

    drive_response = client.post(
        "/api/import/resources",
        files=[("files", ("C:/secret.mp3", b"audio", "audio/mpeg"))],
    )

    assert drive_response.status_code == 400
    assert (
        drive_response.json()["detail"]
        == "Uploaded file path cannot contain drive or stream separators."
    )

    get_settings.cache_clear()


def test_import_upload_rejects_too_many_files(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_MAX_UPLOAD_FILE_COUNT", "1")
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/excel-files",
        files=[
            (
                "files",
                (
                    "nouns-a.xlsx",
                    _workbook_bytes(),
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            ),
            (
                "files",
                (
                    "nouns-b.xlsx",
                    _workbook_bytes(),
                    "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                ),
            ),
        ],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == (
        "Upload contains too many files: 2 received, maximum is 1."
    )

    get_settings.cache_clear()


def test_resource_upload_rejects_oversized_file_without_partial_commit(
    tmp_path,
    monkeypatch,
):
    monkeypatch.setenv("FRENCH_VOCAB_MAX_UPLOAD_FILE_BYTES", "4")
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[("files", ("audio/chat.mp3", b"audio", "audio/mpeg"))],
    )

    assert response.status_code == 400
    assert "Uploaded file exceeds configured size limit" in response.json()["detail"]
    assert not (tmp_path / "media" / "audio" / "audio" / "chat.mp3").exists()

    get_settings.cache_clear()


def test_resource_upload_rejects_zip_with_too_many_entries(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_MAX_ZIP_ENTRIES", "2")
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[("files", ("resources.zip", _zip_bytes(), "application/zip"))],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == (
        "Resource ZIP contains too many entries: resources.zip has 3, maximum is 2."
    )
    assert not (tmp_path / "media" / "images" / "images" / "chat.jpg").exists()

    get_settings.cache_clear()


def test_resource_upload_rejects_zip_uncompressed_size_limit(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_MAX_ZIP_UNCOMPRESSED_BYTES", "4")
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[("files", ("resources.zip", _zip_bytes(), "application/zip"))],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == (
        "Resource ZIP is too large after decompression: resources.zip exceeds 4 bytes."
    )
    assert not (tmp_path / "media" / "images" / "images" / "chat.jpg").exists()

    get_settings.cache_clear()


def test_resource_upload_rejects_high_compression_ratio_zip(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_MAX_ZIP_COMPRESSION_RATIO", "2")
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[("files", ("resources.zip", _high_ratio_zip_bytes(), "application/zip"))],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == (
        "Resource ZIP entry compression ratio is too high: "
        "resources.zip contains images/repeated.jpg."
    )
    assert not (tmp_path / "media" / "images" / "images" / "repeated.jpg").exists()

    get_settings.cache_clear()


def test_resource_upload_rejects_zip_path_traversal_without_partial_extract(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[("files", ("resources.zip", _unsafe_zip_bytes(), "application/zip"))],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == "Uploaded file path cannot contain '..'."
    assert not (tmp_path / "media" / "audio" / "safe-before-error.mp3").exists()
    assert not (tmp_path / "evil.mp3").exists()

    get_settings.cache_clear()


@pytest.mark.parametrize(
    ("zip_bytes", "expected_detail"),
    [
        (_unsafe_zip_bytes(), "Uploaded file path cannot contain '..'."),
        (_absolute_path_zip_bytes(), "Uploaded file path must be relative."),
        (
            _duplicate_member_zip_bytes(),
            "Resource ZIP contains duplicate entry: resources.zip has audio/chat.mp3.",
        ),
    ],
    ids=["traversal", "absolute-path", "duplicate-member"],
)
def test_w01_p0_imp_001_malicious_zip_failure_preserves_existing_media(
    tmp_path,
    monkeypatch,
    zip_bytes,
    expected_detail,
):
    client = _client(tmp_path, monkeypatch)
    existing_audio = tmp_path / "media" / "audio" / "audio" / "chat.mp3"
    existing_audio.parent.mkdir(parents=True)
    existing_audio.write_bytes(b"stable-audio")

    response = client.post(
        "/api/import/resources",
        files=[("files", ("resources.zip", zip_bytes, "application/zip"))],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == expected_detail
    assert existing_audio.read_bytes() == b"stable-audio"
    assert not (tmp_path / "evil.mp3").exists()
    assert not (tmp_path / "absolute" / "evil.mp3").exists()
    resource_uploads = tmp_path / "uploads" / "resources"
    assert not resource_uploads.exists() or not any(resource_uploads.rglob("*"))

    get_settings.cache_clear()


def test_resource_upload_failure_does_not_partially_commit_media(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    existing_audio = tmp_path / "media" / "audio" / "audio" / "chat.mp3"
    existing_audio.parent.mkdir(parents=True)
    existing_audio.write_bytes(b"previous-audio")

    response = client.post(
        "/api/import/resources",
        files=[
            ("files", ("audio/chat.mp3", b"new-audio", "audio/mpeg")),
            ("files", ("../evil.mp3", b"not allowed", "audio/mpeg")),
        ],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == "Uploaded file path cannot contain '..'."
    assert existing_audio.read_bytes() == b"previous-audio"
    assert not (tmp_path / "evil.mp3").exists()
    resource_uploads = tmp_path / "uploads" / "resources"
    assert not resource_uploads.exists() or not any(resource_uploads.rglob("*"))

    get_settings.cache_clear()


def test_resource_upload_without_excel_references_marks_assets_unreferenced(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[
            ("files", ("images/chat.jpg", b"image", "image/jpeg")),
            ("files", ("audio/chat.mp3", b"audio", "audio/mpeg")),
        ],
    )

    assert response.status_code == 200
    payload = response.json()
    assert [issue["media_filename"] for issue in payload["unreferenced_media_infos"]] == [
        "images/chat.jpg",
        "audio/chat.mp3",
    ]
    assert payload["missing_media_warnings"] == []
    assert (tmp_path / "media" / "images" / "images" / "chat.jpg").is_file()
    assert (tmp_path / "media" / "audio" / "audio" / "chat.mp3").is_file()

    get_settings.cache_clear()


def test_resource_upload_reports_invalid_expected_media_reference_without_crashing(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    references = [
        {
            "media_type": "image",
            "media_filename": "../evil.jpg",
            "source_excel_file": "nouns.xlsx",
            "source_sheet_name": "Animals",
            "source_row_number": 2,
            "field_name": "image1",
            "card_key": "chat_fr",
        }
    ]

    response = client.post(
        "/api/import/resources",
        data={"expected_media_references_json": json.dumps(references)},
        files=[("files", ("chat.jpg", b"image", "image/jpeg"))],
    )

    assert response.status_code == 200
    payload = response.json()
    assert payload["missing_media_warnings"] == []
    assert payload["invalid_media_errors"] == [
        {
            "severity": "error",
            "issue_type": "invalid_media_filename",
            "message": "Referenced media filename is not a safe relative path: ../evil.jpg",
            "excel_file": "nouns.xlsx",
            "sheet_name": "Animals",
            "row_number": 2,
            "card_key": "chat_fr",
            "field_name": "image1",
            "media_filename": "../evil.jpg",
            "suggested_fix": "Use a filename or safe subfolder path without '..', drive letters, or absolute paths.",
        }
    ]

    get_settings.cache_clear()


def test_resource_upload_rejects_invalid_expected_media_json(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        data={"expected_media_references_json": "{not-json"},
        files=[("files", ("chat.mp3", b"audio", "audio/mpeg"))],
    )

    assert response.status_code == 400
    assert response.json()["detail"] == "expected_media_references_json must be valid JSON."

    get_settings.cache_clear()


@pytest.mark.parametrize(
    ("filename", "expected_status", "expected_detail", "expected_stored_path"),
    [
        ("..\\evil.jpg", 400, "Uploaded file path cannot contain '..'.", None),
        ("safe/../../evil.jpg", 400, "Uploaded file path cannot contain '..'.", None),
        (
            "C:/temp/evil.jpg",
            400,
            "Uploaded file path cannot contain drive or stream separators.",
            None,
        ),
        ("/absolute/evil.jpg", 400, "Uploaded file path must be relative.", None),
        ("safe//nested///file.jpg", 200, None, "media/images/safe/nested/file.jpg"),
    ],
    ids=[
        "windows-parent",
        "nested-parent",
        "drive-prefix",
        "absolute",
        "repeated-separators",
    ],
)
def test_w01_p2_fuzz_001_resource_upload_path_normalization_cases(
    tmp_path,
    monkeypatch,
    filename,
    expected_status,
    expected_detail,
    expected_stored_path,
):
    client = _client(tmp_path, monkeypatch)

    response = client.post(
        "/api/import/resources",
        files=[("files", (filename, b"image", "image/jpeg"))],
    )

    assert response.status_code == expected_status
    if expected_detail is not None:
        assert response.json()["detail"] == expected_detail
        assert not (tmp_path / "evil.jpg").exists()
        assert not (tmp_path / "absolute" / "evil.jpg").exists()
        assert not (tmp_path / "media" / "images" / "evil.jpg").exists()
    else:
        payload = response.json()
        assert payload["image_count"] == 1
        assert payload["assets"][0]["relative_path"] == "safe/nested/file.jpg"
        assert payload["assets"][0]["stored_path"] == expected_stored_path
        assert (tmp_path / expected_stored_path).is_file()

    get_settings.cache_clear()
