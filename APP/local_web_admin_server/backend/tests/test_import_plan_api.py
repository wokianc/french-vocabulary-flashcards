from __future__ import annotations

from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app


def _sample_payload() -> dict:
    return {
        "source_excel_files": [
            {
                "file_id": "excel-1",
                "file_name": "Nouns_A.xlsx",
                "sheet_count": 1,
            }
        ],
        "source_sheets": [
            {
                "sheet_id": "sheet-food",
                "excel_file_name": "Nouns_A.xlsx",
                "sheet_name": "Food",
                "row_count": 12,
            }
        ],
        "mobile_groups": [
            {
                "group_id": "group-food",
                "group_name": "Daily Food",
                "sort_order": 1,
                "sheets": [
                    {
                        "sheet_id": "sheet-food",
                        "excel_file_name": "Nouns_A.xlsx",
                        "sheet_name": "Food",
                        "sheet_order": 1,
                        "row_count": 12,
                    }
                ],
            }
        ],
        "validation_summary": {
            "error_count": 0,
            "warning_count": 0,
            "info_count": 0,
        },
    }


def _client(monkeypatch, tmp_path) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    get_settings.cache_clear()
    return TestClient(create_app())


def test_import_plan_api_crud_duplicate_and_exports(monkeypatch, tmp_path):
    client = _client(monkeypatch, tmp_path)

    create_response = client.post(
        "/api/import-plans",
        json={"plan_name": "Starter Plan", "payload": _sample_payload()},
    )
    assert create_response.status_code == 201
    created = create_response.json()

    list_response = client.get("/api/import-plans")
    assert list_response.status_code == 200
    assert list_response.json()["plans"][0]["plan_id"] == created["plan_id"]

    get_response = client.get(f"/api/import-plans/{created['plan_id']}")
    assert get_response.status_code == 200
    assert get_response.json()["payload"]["mobile_groups"][0]["group_name"] == "Daily Food"

    update_response = client.put(
        f"/api/import-plans/{created['plan_id']}",
        json={"plan_name": "Updated Plan", "payload": _sample_payload()},
    )
    assert update_response.status_code == 200
    assert update_response.json()["plan_name"] == "Updated Plan"

    duplicate_response = client.post(
        f"/api/import-plans/{created['plan_id']}/duplicate",
        json={"plan_name": "Updated Plan Copy"},
    )
    assert duplicate_response.status_code == 201
    assert duplicate_response.json()["plan_id"] != created["plan_id"]

    json_export_response = client.get(f"/api/import-plans/{created['plan_id']}/export.json")
    assert json_export_response.status_code == 200
    assert json_export_response.headers["content-type"].startswith("application/json")
    assert "attachment" in json_export_response.headers["content-disposition"]

    excel_export_response = client.get(f"/api/import-plans/{created['plan_id']}/export.xlsx")
    assert excel_export_response.status_code == 200
    assert excel_export_response.headers["content-type"].startswith(
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet"
    )
    assert excel_export_response.content.startswith(b"PK")

    delete_response = client.delete(f"/api/import-plans/{created['plan_id']}")
    assert delete_response.status_code == 204

    missing_response = client.get(f"/api/import-plans/{created['plan_id']}")
    assert missing_response.status_code == 404

    get_settings.cache_clear()


def test_import_plan_api_duplicate_without_name_truncates_long_copy_name(monkeypatch, tmp_path):
    client = _client(monkeypatch, tmp_path)
    long_name = "A" * 120
    create_response = client.post(
        "/api/import-plans",
        json={"plan_name": long_name, "payload": _sample_payload()},
    )
    assert create_response.status_code == 201

    duplicate_response = client.post(
        f"/api/import-plans/{create_response.json()['plan_id']}/duplicate",
        json={},
    )

    assert duplicate_response.status_code == 201
    assert duplicate_response.json()["plan_name"].endswith(" Copy")
    assert len(duplicate_response.json()["plan_name"]) == 120
    get_settings.cache_clear()


def test_import_plan_api_import_json_creates_new_plan(monkeypatch, tmp_path):
    client = _client(monkeypatch, tmp_path)
    create_response = client.post(
        "/api/import-plans",
        json={"plan_name": "Starter Plan", "payload": _sample_payload()},
    )
    exported_plan = create_response.json()

    import_response = client.post(
        "/api/import-plans/import-json",
        json={"plan": exported_plan, "plan_name": "Imported Plan"},
    )

    assert import_response.status_code == 201
    assert import_response.json()["plan_name"] == "Imported Plan"
    assert import_response.json()["plan_id"] != exported_plan["plan_id"]

    get_settings.cache_clear()


def test_import_plan_api_rejects_invalid_plan_shape(monkeypatch, tmp_path):
    client = _client(monkeypatch, tmp_path)

    response = client.post(
        "/api/import-plans",
        json={"plan_name": "Broken Plan", "payload": {"mobile_groups": []}},
    )

    assert response.status_code == 422
    get_settings.cache_clear()
