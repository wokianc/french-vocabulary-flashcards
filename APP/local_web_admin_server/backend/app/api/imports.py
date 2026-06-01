from __future__ import annotations

import json
from typing import Any

from fastapi import APIRouter, File, Form, HTTPException, Request, UploadFile
from pydantic import BaseModel

from backend.app.services.import_uploads import (
    ImportUploadLimits,
    ImportUploadError,
    save_and_parse_excel_uploads,
    save_resource_uploads,
)


router = APIRouter(prefix="/import", tags=["import"])


class CardKeyReference(BaseModel):
    card_key: str
    source_row_number: int


class SheetSummary(BaseModel):
    sheet_name: str
    row_count: int
    media_reference_count: int
    card_key_references: list[CardKeyReference]


class MediaReference(BaseModel):
    media_type: str
    media_filename: str
    source_excel_file: str
    source_sheet_name: str
    source_row_number: int
    field_name: str
    card_key: str | None = None


class ExcelFileSummary(BaseModel):
    file_name: str
    stored_path: str | None = None
    sheets: list[SheetSummary]
    error: str | None = None


class ExcelUploadResponse(BaseModel):
    upload_batch_id: str
    files: list[ExcelFileSummary]
    total_files: int
    total_sheets: int
    total_rows: int
    media_references: list[MediaReference]


class ResourceAssetSummary(BaseModel):
    file_name: str
    relative_path: str
    stored_path: str
    media_type: str
    source_type: str
    size_bytes: int
    sha256: str


class ValidationIssue(BaseModel):
    severity: str
    issue_type: str
    message: str
    excel_file: str | None = None
    sheet_name: str | None = None
    row_number: int | None = None
    card_key: str | None = None
    field_name: str | None = None
    media_filename: str
    suggested_fix: str


class ResourceUploadResponse(BaseModel):
    upload_batch_id: str
    assets: list[ResourceAssetSummary]
    ignored_files: list[str]
    invalid_media_errors: list[ValidationIssue]
    missing_media_warnings: list[ValidationIssue]
    unreferenced_media_infos: list[ValidationIssue]
    image_count: int
    audio_count: int
    zip_count: int


@router.post("/excel-files", response_model=ExcelUploadResponse)
def upload_excel_files(request: Request, files: list[UploadFile] = File(...)) -> dict:
    try:
        settings = request.app.state.settings
        return save_and_parse_excel_uploads(
            files,
            settings.data_dir,
            ImportUploadLimits.from_settings(settings),
        )
    except ImportUploadError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.post("/resources", response_model=ResourceUploadResponse)
def upload_resources(
    request: Request,
    files: list[UploadFile] = File(...),
    expected_media_references_json: str = Form("[]"),
) -> dict:
    expected_media_references = _parse_expected_media_references(expected_media_references_json)
    try:
        settings = request.app.state.settings
        return save_resource_uploads(
            files,
            settings.data_dir,
            expected_media_references,
            ImportUploadLimits.from_settings(settings),
        )
    except ImportUploadError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


def _parse_expected_media_references(raw_json: str) -> list[dict[str, Any]]:
    try:
        parsed = json.loads(raw_json)
    except json.JSONDecodeError as exc:
        raise HTTPException(
            status_code=400,
            detail="expected_media_references_json must be valid JSON.",
        ) from exc

    if not isinstance(parsed, list):
        raise HTTPException(
            status_code=400,
            detail="expected_media_references_json must contain a JSON array.",
        )

    return [item for item in parsed if isinstance(item, dict)]
