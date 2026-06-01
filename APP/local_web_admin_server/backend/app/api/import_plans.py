from __future__ import annotations

import re

from fastapi import APIRouter, HTTPException, Request, Response, status

from backend.app.schemas.import_plans import (
    DuplicateImportPlanRequest,
    ImportPlanJsonImportRequest,
    ImportPlanListResponse,
    ImportPlanResponse,
    ImportPlanWrite,
)
from backend.app.services.import_plan_service import (
    ImportPlanNotFoundError,
    ImportPlanService,
)
from backend.app.services.storage_paths import LocalStoragePaths


router = APIRouter(prefix="/import-plans", tags=["import plans"])
HTTP_UNPROCESSABLE_CONTENT = 422


@router.get("", response_model=ImportPlanListResponse)
def list_import_plans(request: Request) -> dict:
    service = _service(request)
    return {"plans": [plan.to_summary_dict() for plan in service.list_plans()]}


@router.post("", response_model=ImportPlanResponse, status_code=status.HTTP_201_CREATED)
def create_import_plan(request: Request, body: ImportPlanWrite) -> dict:
    service = _service(request)
    try:
        return service.create_plan(body.plan_name, body.payload).to_dict()
    except ValueError as exc:
        raise HTTPException(status_code=HTTP_UNPROCESSABLE_CONTENT, detail=str(exc)) from exc


@router.post(
    "/import-json",
    response_model=ImportPlanResponse,
    status_code=status.HTTP_201_CREATED,
)
def import_plan_json(request: Request, body: ImportPlanJsonImportRequest) -> dict:
    service = _service(request)
    try:
        return service.import_plan_json(body.plan, body.plan_name).to_dict()
    except ValueError as exc:
        raise HTTPException(status_code=HTTP_UNPROCESSABLE_CONTENT, detail=str(exc)) from exc


@router.get("/{plan_id}", response_model=ImportPlanResponse)
def get_import_plan(request: Request, plan_id: str) -> dict:
    try:
        return _service(request).get_plan(plan_id).to_dict()
    except ImportPlanNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Import plan not found") from exc


@router.put("/{plan_id}", response_model=ImportPlanResponse)
def update_import_plan(request: Request, plan_id: str, body: ImportPlanWrite) -> dict:
    service = _service(request)
    try:
        return service.update_plan(plan_id, body.plan_name, body.payload).to_dict()
    except ImportPlanNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Import plan not found") from exc
    except ValueError as exc:
        raise HTTPException(status_code=HTTP_UNPROCESSABLE_CONTENT, detail=str(exc)) from exc


@router.post(
    "/{plan_id}/duplicate",
    response_model=ImportPlanResponse,
    status_code=status.HTTP_201_CREATED,
)
def duplicate_import_plan(
    request: Request,
    plan_id: str,
    body: DuplicateImportPlanRequest,
) -> dict:
    try:
        return _service(request).duplicate_plan(plan_id, body.plan_name).to_dict()
    except ImportPlanNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Import plan not found") from exc
    except ValueError as exc:
        raise HTTPException(status_code=HTTP_UNPROCESSABLE_CONTENT, detail=str(exc)) from exc


@router.delete("/{plan_id}", status_code=status.HTTP_204_NO_CONTENT)
def delete_import_plan(request: Request, plan_id: str) -> Response:
    try:
        deleted = _service(request).delete_plan(plan_id)
    except ImportPlanNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Import plan not found") from exc
    if not deleted:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Import plan not found")
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/{plan_id}/export.json")
def export_import_plan_json(request: Request, plan_id: str) -> Response:
    service = _service(request)
    try:
        record = service.get_plan(plan_id)
        content = service.export_plan_json(plan_id)
    except ImportPlanNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Import plan not found") from exc

    return Response(
        content=content,
        media_type="application/json; charset=utf-8",
        headers={"Content-Disposition": _attachment_header(record.plan_name, "json")},
    )


@router.get("/{plan_id}/export.xlsx")
def export_import_plan_excel(request: Request, plan_id: str) -> Response:
    service = _service(request)
    try:
        record = service.get_plan(plan_id)
        content = service.export_plan_excel(plan_id)
    except ImportPlanNotFoundError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Import plan not found") from exc

    return Response(
        content=content,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={"Content-Disposition": _attachment_header(record.plan_name, "xlsx")},
    )


def _service(request: Request) -> ImportPlanService:
    settings = request.app.state.settings
    storage = LocalStoragePaths(settings.data_dir)
    return ImportPlanService(
        storage.import_plans_dir,
        database_path=settings.database_path,
    )


def _attachment_header(plan_name: str, extension: str) -> str:
    filename = re.sub(r"[^A-Za-z0-9._-]+", "_", plan_name).strip("._") or "import_plan"
    return f'attachment; filename="{filename}.{extension}"'
