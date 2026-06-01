from __future__ import annotations

import json
import re
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path
from typing import Any
from uuid import uuid4

from backend.app.db.connection import transaction
from backend.app.db.migrations import initialize_database
from backend.app.utils.xlsx_writer import build_xlsx_workbook


SCHEMA_VERSION = 1
MAX_PLAN_NAME_LENGTH = 120
PLAN_ID_PATTERN = re.compile(
    r"^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$"
)


class ImportPlanNotFoundError(Exception):
    pass


@dataclass(frozen=True)
class ImportPlanRecord:
    plan_id: str
    plan_name: str
    created_at: str
    updated_at: str
    payload: dict[str, Any]
    schema_version: int = SCHEMA_VERSION

    @property
    def group_count(self) -> int:
        return len(self.payload.get("mobile_groups", []))

    @property
    def source_sheet_count(self) -> int:
        source_sheets = self.payload.get("source_sheets", [])
        if isinstance(source_sheets, list) and source_sheets:
            return len(source_sheets)

        seen: set[tuple[str, str]] = set()
        for group in self.payload.get("mobile_groups", []):
            for sheet in group.get("sheets", []):
                seen.add((str(sheet.get("excel_file_name", "")), str(sheet.get("sheet_name", ""))))
        return len(seen)

    def to_summary_dict(self) -> dict[str, Any]:
        return {
            "plan_id": self.plan_id,
            "plan_name": self.plan_name,
            "created_at": self.created_at,
            "updated_at": self.updated_at,
            "group_count": self.group_count,
            "source_sheet_count": self.source_sheet_count,
        }

    def to_dict(self) -> dict[str, Any]:
        return {
            **self.to_summary_dict(),
            "schema_version": self.schema_version,
            "payload": self.payload,
        }


class ImportPlanService:
    def __init__(self, plans_dir: Path, database_path: Path | None = None) -> None:
        self.plans_dir = plans_dir
        self.database_path = database_path
        self.plans_dir.mkdir(parents=True, exist_ok=True)
        if self.database_path is not None:
            initialize_database(self.database_path)

    def list_plans(self) -> list[ImportPlanRecord]:
        records = []
        for path in self.plans_dir.glob("*.json"):
            try:
                records.append(self._read_plan_file(path))
            except (OSError, ValueError, json.JSONDecodeError):
                continue
        return sorted(records, key=lambda plan: (plan.updated_at, plan.plan_name), reverse=True)

    def get_plan(self, plan_id: str) -> ImportPlanRecord:
        path = self._plan_file(plan_id)
        if not path.exists():
            raise ImportPlanNotFoundError(plan_id)
        return self._read_plan_file(path)

    def create_plan(self, plan_name: str, payload: dict[str, Any]) -> ImportPlanRecord:
        now = _utc_timestamp()
        record = ImportPlanRecord(
            plan_id=str(uuid4()),
            plan_name=_normalize_plan_name(plan_name),
            created_at=now,
            updated_at=now,
            payload=_normalize_payload(payload),
        )
        self._write_plan(record)
        return record

    def update_plan(
        self,
        plan_id: str,
        plan_name: str,
        payload: dict[str, Any],
    ) -> ImportPlanRecord:
        existing = self.get_plan(plan_id)
        record = ImportPlanRecord(
            plan_id=existing.plan_id,
            plan_name=_normalize_plan_name(plan_name),
            created_at=existing.created_at,
            updated_at=_utc_timestamp(),
            payload=_normalize_payload(payload),
        )
        self._write_plan(record)
        return record

    def duplicate_plan(self, plan_id: str, plan_name: str | None = None) -> ImportPlanRecord:
        existing = self.get_plan(plan_id)
        return self.create_plan(plan_name or _copy_plan_name(existing.plan_name), existing.payload)

    def delete_plan(self, plan_id: str) -> bool:
        path = self._plan_file(plan_id)
        if not path.exists():
            return False
        path.unlink()
        self._delete_plan_index(plan_id)
        return True

    def export_plan_json(self, plan_id: str) -> bytes:
        record = self.get_plan(plan_id)
        return json.dumps(record.to_dict(), ensure_ascii=False, indent=2).encode("utf-8")

    def import_plan_json(
        self,
        exported_plan: dict[str, Any],
        plan_name: str | None = None,
    ) -> ImportPlanRecord:
        if "payload" not in exported_plan:
            raise ValueError("imported plan must contain payload")
        imported_name = plan_name or str(exported_plan.get("plan_name", "")).strip()
        return self.create_plan(imported_name, exported_plan["payload"])

    def export_plan_excel(self, plan_id: str) -> bytes:
        record = self.get_plan(plan_id)
        workbook = build_xlsx_workbook(_workbook_rows(record))
        return workbook.getvalue()

    def _plan_file(self, plan_id: str) -> Path:
        if not PLAN_ID_PATTERN.fullmatch(plan_id):
            raise ImportPlanNotFoundError(plan_id)
        return self.plans_dir / f"{plan_id}.json"

    def _read_plan_file(self, path: Path) -> ImportPlanRecord:
        data = json.loads(path.read_text(encoding="utf-8"))
        payload = _normalize_payload(data["payload"])
        return ImportPlanRecord(
            plan_id=str(data["plan_id"]),
            plan_name=_normalize_plan_name(str(data["plan_name"])),
            created_at=str(data["created_at"]),
            updated_at=str(data["updated_at"]),
            payload=payload,
            schema_version=int(data.get("schema_version", SCHEMA_VERSION)),
        )

    def _write_plan(self, record: ImportPlanRecord) -> None:
        path = self._plan_file(record.plan_id)
        tmp_path = path.with_suffix(".json.tmp")
        tmp_path.write_text(
            json.dumps(record.to_dict(), ensure_ascii=False, indent=2),
            encoding="utf-8",
        )
        tmp_path.replace(path)
        self._upsert_plan_index(record)

    def _upsert_plan_index(self, record: ImportPlanRecord) -> None:
        if self.database_path is None:
            return
        plan_json = json.dumps(record.to_dict(), ensure_ascii=False, indent=2)
        with transaction(self.database_path) as connection:
            connection.execute(
                """
                INSERT INTO import_plans (id, plan_name, plan_json, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    plan_name = excluded.plan_name,
                    plan_json = excluded.plan_json,
                    updated_at = excluded.updated_at
                """,
                (
                    record.plan_id,
                    record.plan_name,
                    plan_json,
                    record.created_at,
                    record.updated_at,
                ),
            )

    def _delete_plan_index(self, plan_id: str) -> None:
        if self.database_path is None:
            return
        with transaction(self.database_path) as connection:
            connection.execute("DELETE FROM import_plans WHERE id = ?", (plan_id,))


def _utc_timestamp() -> str:
    return datetime.now(UTC).replace(microsecond=0).isoformat().replace("+00:00", "Z")


def _normalize_plan_name(plan_name: str) -> str:
    normalized = plan_name.strip()
    if not normalized:
        raise ValueError("plan_name must not be empty")
    if len(normalized) > MAX_PLAN_NAME_LENGTH:
        raise ValueError("plan_name must be 120 characters or fewer")
    return normalized


def _copy_plan_name(plan_name: str) -> str:
    suffix = " Copy"
    base = plan_name.strip() or "Import Plan"
    available = MAX_PLAN_NAME_LENGTH - len(suffix)
    return f"{base[:available].rstrip()}{suffix}"


def _normalize_payload(payload: dict[str, Any]) -> dict[str, Any]:
    if not isinstance(payload, dict):
        raise ValueError("payload must be an object")

    normalized = dict(payload)
    source_excel_files = _required_list(normalized, "source_excel_files")
    source_sheets = _required_list(normalized, "source_sheets")
    mobile_groups = _required_list(normalized, "mobile_groups")

    if not mobile_groups:
        raise ValueError("payload.mobile_groups must contain at least one group")

    normalized["source_excel_files"] = [_normalize_source_file(item) for item in source_excel_files]
    normalized["source_sheets"] = [_normalize_source_sheet(item) for item in source_sheets]
    normalized["mobile_groups"] = [_normalize_mobile_group(item) for item in mobile_groups]
    normalized["validation_summary"] = _normalize_validation_summary(
        normalized.get("validation_summary", {})
    )
    return normalized


def _required_list(payload: dict[str, Any], key: str) -> list[Any]:
    value = payload.get(key)
    if not isinstance(value, list):
        raise ValueError(f"payload.{key} must be a list")
    return value


def _normalize_source_file(item: Any) -> dict[str, Any]:
    if not isinstance(item, dict):
        raise ValueError("source_excel_files entries must be objects")
    file_name = _required_text(item, "file_name")
    return {
        **item,
        "file_name": file_name,
        "sheet_count": _non_negative_int(item.get("sheet_count", 0), "sheet_count"),
    }


def _normalize_source_sheet(item: Any) -> dict[str, Any]:
    if not isinstance(item, dict):
        raise ValueError("source_sheets entries must be objects")
    stored_path = str(item.get("stored_path", "")).strip()
    return {
        **item,
        "excel_file_name": _required_text(item, "excel_file_name"),
        "sheet_name": _required_text(item, "sheet_name"),
        "row_count": _non_negative_int(item.get("row_count", 0), "row_count"),
        "validation_status": str(item.get("validation_status", "unknown")),
        **({"stored_path": stored_path} if stored_path else {}),
    }


def _normalize_mobile_group(item: Any) -> dict[str, Any]:
    if not isinstance(item, dict):
        raise ValueError("mobile_groups entries must be objects")
    sheets = item.get("sheets")
    if not isinstance(sheets, list):
        raise ValueError("mobile_groups entries must contain sheets list")
    return {
        **item,
        "group_name": _required_text(item, "group_name"),
        "sort_order": _non_negative_int(item.get("sort_order", 0), "sort_order"),
        "sheets": [_normalize_group_sheet(sheet) for sheet in sheets],
    }


def _normalize_group_sheet(item: Any) -> dict[str, Any]:
    if not isinstance(item, dict):
        raise ValueError("group sheets entries must be objects")
    stored_path = str(item.get("stored_path", "")).strip()
    return {
        **item,
        "excel_file_name": _required_text(item, "excel_file_name"),
        "sheet_name": _required_text(item, "sheet_name"),
        "sheet_order": _non_negative_int(item.get("sheet_order", 0), "sheet_order"),
        "row_count": _non_negative_int(item.get("row_count", 0), "row_count"),
        **({"stored_path": stored_path} if stored_path else {}),
    }


def _normalize_validation_summary(value: Any) -> dict[str, int]:
    if not isinstance(value, dict):
        value = {}
    return {
        "error_count": _non_negative_int(value.get("error_count", 0), "error_count"),
        "warning_count": _non_negative_int(value.get("warning_count", 0), "warning_count"),
        "info_count": _non_negative_int(value.get("info_count", 0), "info_count"),
    }


def _required_text(item: dict[str, Any], key: str) -> str:
    value = str(item.get(key, "")).strip()
    if not value:
        raise ValueError(f"{key} must not be empty")
    return value


def _non_negative_int(value: Any, key: str) -> int:
    try:
        parsed = int(value)
    except (TypeError, ValueError) as exc:
        raise ValueError(f"{key} must be a non-negative integer") from exc
    if parsed < 0:
        raise ValueError(f"{key} must be a non-negative integer")
    return parsed


def _workbook_rows(record: ImportPlanRecord) -> list[tuple[str, list[list[Any]]]]:
    payload = record.payload
    validation_summary = payload["validation_summary"]

    return [
        (
            "PlanSummary",
            [
                ["Field", "Value"],
                ["Plan ID", record.plan_id],
                ["Plan Name", record.plan_name],
                ["Created At", record.created_at],
                ["Updated At", record.updated_at],
                ["Mobile Groups", record.group_count],
                ["Source Sheets", record.source_sheet_count],
                ["Errors", validation_summary["error_count"]],
                ["Warnings", validation_summary["warning_count"]],
                ["Info", validation_summary["info_count"]],
            ],
        ),
        ("MobileGroups", _mobile_group_rows(payload["mobile_groups"])),
        ("GroupSheets", _group_sheet_rows(payload["mobile_groups"])),
        ("SourceSheets", _source_sheet_rows(payload["source_sheets"])),
        ("ValidationSummary", _validation_rows(validation_summary)),
    ]


def _mobile_group_rows(groups: list[dict[str, Any]]) -> list[list[Any]]:
    rows: list[list[Any]] = [
        ["group_id", "group_name", "sort_order", "sheet_count", "card_count_estimate"]
    ]
    for group in sorted(groups, key=lambda item: item["sort_order"]):
        rows.append(
            [
                group.get("group_id", ""),
                group["group_name"],
                group["sort_order"],
                len(group["sheets"]),
                sum(sheet["row_count"] for sheet in group["sheets"]),
            ]
        )
    return rows


def _group_sheet_rows(groups: list[dict[str, Any]]) -> list[list[Any]]:
    rows: list[list[Any]] = [
        [
            "group_id",
            "group_name",
            "sheet_order",
            "excel_file_name",
            "sheet_name",
            "row_count",
            "sheet_id",
            "stored_path",
        ]
    ]
    for group in sorted(groups, key=lambda item: item["sort_order"]):
        for sheet in sorted(group["sheets"], key=lambda item: item["sheet_order"]):
            rows.append(
                [
                    group.get("group_id", ""),
                    group["group_name"],
                    sheet["sheet_order"],
                    sheet["excel_file_name"],
                    sheet["sheet_name"],
                    sheet["row_count"],
                    sheet.get("sheet_id", ""),
                    sheet.get("stored_path", ""),
                ]
            )
    return rows


def _source_sheet_rows(source_sheets: list[dict[str, Any]]) -> list[list[Any]]:
    rows: list[list[Any]] = [
        ["sheet_id", "excel_file_name", "sheet_name", "row_count", "validation_status", "stored_path"]
    ]
    for sheet in source_sheets:
        rows.append(
            [
                sheet.get("sheet_id", ""),
                sheet["excel_file_name"],
                sheet["sheet_name"],
                sheet["row_count"],
                sheet["validation_status"],
                sheet.get("stored_path", ""),
            ]
        )
    return rows


def _validation_rows(validation_summary: dict[str, int]) -> list[list[Any]]:
    return [
        ["severity", "count"],
        ["error", validation_summary["error_count"]],
        ["warning", validation_summary["warning_count"]],
        ["info", validation_summary["info_count"]],
    ]
