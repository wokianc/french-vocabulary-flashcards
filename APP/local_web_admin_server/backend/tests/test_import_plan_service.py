from __future__ import annotations

import json
from io import BytesIO
from zipfile import ZipFile

from openpyxl import load_workbook
import pytest

from backend.app.services.import_plan_service import (
    ImportPlanNotFoundError,
    ImportPlanService,
)


def _sample_payload() -> dict:
    return {
        "source_excel_files": [
            {
                "file_id": "excel-1",
                "file_name": "Nouns_A.xlsx",
                "sheet_count": 2,
            }
        ],
        "source_sheets": [
            {
                "sheet_id": "sheet-food",
                "excel_file_name": "Nouns_A.xlsx",
                "sheet_name": "Food",
                "row_count": 42,
                "validation_status": "valid",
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
                        "row_count": 42,
                    }
                ],
            }
        ],
        "validation_summary": {
            "error_count": 0,
            "warning_count": 1,
            "info_count": 0,
        },
    }


def test_import_plan_service_persists_and_lists_plans(tmp_path):
    service = ImportPlanService(tmp_path)

    created = service.create_plan("  Starter Plan  ", _sample_payload())
    reloaded = service.get_plan(created.plan_id)
    summaries = service.list_plans()

    assert created.plan_id
    assert created.plan_name == "Starter Plan"
    assert created.group_count == 1
    assert created.source_sheet_count == 1
    assert reloaded.payload["mobile_groups"][0]["group_name"] == "Daily Food"
    assert [summary.plan_id for summary in summaries] == [created.plan_id]


def test_import_plan_service_updates_duplicates_and_deletes_plans(tmp_path):
    service = ImportPlanService(tmp_path)
    created = service.create_plan("Original", _sample_payload())

    updated_payload = _sample_payload()
    updated_payload["mobile_groups"][0]["group_name"] = "Food Review"
    updated = service.update_plan(created.plan_id, "Updated", updated_payload)
    duplicate = service.duplicate_plan(created.plan_id, "Updated Copy")
    deleted = service.delete_plan(created.plan_id)

    assert updated.plan_name == "Updated"
    assert updated.payload["mobile_groups"][0]["group_name"] == "Food Review"
    assert duplicate.plan_name == "Updated Copy"
    assert duplicate.plan_id != created.plan_id
    assert deleted is True
    with pytest.raises(ImportPlanNotFoundError):
        service.get_plan(created.plan_id)


def test_import_plan_service_duplicate_default_name_stays_within_limit(tmp_path):
    service = ImportPlanService(tmp_path)
    created = service.create_plan("A" * 120, _sample_payload())

    duplicate = service.duplicate_plan(created.plan_id)

    assert duplicate.plan_name.endswith(" Copy")
    assert len(duplicate.plan_name) == 120
    assert duplicate.payload == created.payload


def test_import_json_rejects_plan_id_reuse_and_keeps_payload(tmp_path):
    service = ImportPlanService(tmp_path)
    created = service.create_plan("Original", _sample_payload())
    exported = json.loads(service.export_plan_json(created.plan_id).decode("utf-8"))

    imported = service.import_plan_json(exported)

    assert imported.plan_id != created.plan_id
    assert imported.plan_name == "Original"
    assert imported.payload == created.payload


def test_export_plan_workbook_contains_required_sheets(tmp_path):
    service = ImportPlanService(tmp_path)
    created = service.create_plan("Starter Plan", _sample_payload())

    workbook_bytes = service.export_plan_excel(created.plan_id)

    with ZipFile(BytesIO(workbook_bytes)) as workbook_zip:
        names = set(workbook_zip.namelist())
        workbook_xml = workbook_zip.read("xl/workbook.xml").decode("utf-8")

    assert "[Content_Types].xml" in names
    assert "xl/worksheets/sheet1.xml" in names
    assert "PlanSummary" in workbook_xml
    assert "MobileGroups" in workbook_xml
    assert "GroupSheets" in workbook_xml
    assert "SourceSheets" in workbook_xml
    assert "ValidationSummary" in workbook_xml


def test_export_plan_workbook_opens_with_expected_mapping_rows(tmp_path):
    service = ImportPlanService(tmp_path)
    created = service.create_plan("Starter Plan", _sample_payload())

    workbook = load_workbook(BytesIO(service.export_plan_excel(created.plan_id)), read_only=True)

    assert workbook.sheetnames == [
        "PlanSummary",
        "MobileGroups",
        "GroupSheets",
        "SourceSheets",
        "ValidationSummary",
    ]
    assert workbook["PlanSummary"]["B2"].value == created.plan_id
    assert workbook["PlanSummary"]["B3"].value == "Starter Plan"
    assert workbook["MobileGroups"]["B2"].value == "Daily Food"
    assert workbook["GroupSheets"]["D2"].value == "Nouns_A.xlsx"
    assert workbook["GroupSheets"]["E2"].value == "Food"
    assert workbook["ValidationSummary"]["B3"].value == 1


@pytest.mark.parametrize("name", ["", "   "])
def test_create_plan_rejects_empty_names(tmp_path, name):
    service = ImportPlanService(tmp_path)

    with pytest.raises(ValueError, match="plan_name"):
        service.create_plan(name, _sample_payload())
