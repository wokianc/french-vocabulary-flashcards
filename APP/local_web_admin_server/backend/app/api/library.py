from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import FileResponse, Response

from backend.app.api.dependencies import require_local_admin_request
from backend.app.schemas.library_build import (
    LibraryBuildFromImportPlanRequest,
    LibraryBuildRequest,
    LibraryBuildResponse,
    LibraryVersionResponse,
)
from backend.app.services.library_build import (
    LibraryBuildError,
    LibraryBuildService,
    get_active_library_bundle,
)
from backend.app.services.library_build_from_plan import (
    LibraryBuildFromPlanError,
    build_library_from_import_plan,
)
from backend.app.services.library_exports import (
    FinalLibraryExcelExportService,
    LibraryExportError,
)


router = APIRouter(
    prefix="/library",
    tags=["library"],
    dependencies=[Depends(require_local_admin_request)],
)


@router.post("/build", response_model=LibraryBuildResponse, status_code=201)
def build_library(request_body: LibraryBuildRequest, request: Request) -> dict:
    service = LibraryBuildService(request.app.state.settings)
    try:
        result = service.build(request_body)
    except LibraryBuildError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from exc

    return {
        "library_id": result.library_id,
        "version": result.version,
        "manifest": result.manifest,
        "bundle_path": result.bundle_path,
        "bundle_size_bytes": result.bundle_size_bytes,
        "bundle_sha256": result.bundle_sha256,
        "warnings": result.warnings,
    }


@router.post("/build-from-import-plan", response_model=LibraryBuildResponse, status_code=201)
def build_library_from_plan(
    request_body: LibraryBuildFromImportPlanRequest,
    request: Request,
) -> dict:
    try:
        result = build_library_from_import_plan(request.app.state.settings, request_body)
    except LibraryBuildFromPlanError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from exc
    except LibraryBuildError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from exc

    return {
        "library_id": result.library_id,
        "version": result.version,
        "manifest": result.manifest,
        "bundle_path": result.bundle_path,
        "bundle_size_bytes": result.bundle_size_bytes,
        "bundle_sha256": result.bundle_sha256,
        "warnings": result.warnings,
    }


@router.get("/final-library.xlsx")
def final_library_excel(request: Request) -> Response:
    service = FinalLibraryExcelExportService(request.app.state.settings)
    try:
        export = service.export_active_library()
    except LibraryExportError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from exc

    return Response(
        content=export.content,
        media_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        headers={
            "Content-Disposition": f'attachment; filename="{export.filename}"',
            "X-Library-Version": export.library_version,
        },
    )


@router.get("/version", response_model=LibraryVersionResponse)
def library_version(
    request: Request,
) -> LibraryVersionResponse:
    active = get_active_library_bundle(request.app.state.settings)
    if active is None:
        return LibraryVersionResponse(
            has_active_library=False,
            library_id=None,
            library_version="not_built",
            bundle_sha256=None,
        )

    return LibraryVersionResponse(
        has_active_library=True,
        library_id=str(active.manifest["library_id"]),
        library_version=str(active.manifest["version"]),
        bundle_sha256=active.bundle_sha256,
    )


@router.get("/manifest")
def library_manifest(
    request: Request,
) -> dict:
    active = get_active_library_bundle(request.app.state.settings)
    if active is None:
        raise HTTPException(status_code=404, detail="No active library version")
    manifest = dict(active.manifest)
    manifest["bundle_url"] = (
        "/api/mobile/library/bundle"
        if request.url.path.startswith("/api/mobile/")
        else "/api/library/bundle"
    )
    return manifest


@router.get("/bundle")
def library_bundle(
    request: Request,
) -> FileResponse:
    active = get_active_library_bundle(request.app.state.settings)
    if active is None:
        raise HTTPException(status_code=404, detail="No active library bundle is available.")

    headers = {
        "X-Library-Version": str(active.manifest["version"]),
        "X-Bundle-SHA256": active.bundle_sha256,
    }
    return FileResponse(
        active.bundle_path,
        media_type="application/zip",
        filename=active.bundle_path.name,
        headers=headers,
    )
