from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Request
from fastapi.responses import FileResponse

from backend.app.api.dependencies import current_session
from backend.app.schemas.library_build import LibraryVersionResponse
from backend.app.services.auth_service import AuthSession
from backend.app.services.library_build import get_active_library_bundle


router = APIRouter(prefix="/library", tags=["mobile-library"])


@router.get("/version", response_model=LibraryVersionResponse)
def mobile_library_version(
    request: Request,
    session: AuthSession = Depends(current_session),
) -> LibraryVersionResponse:
    _ = session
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
def mobile_library_manifest(
    request: Request,
    session: AuthSession = Depends(current_session),
) -> dict:
    _ = session
    active = get_active_library_bundle(request.app.state.settings)
    if active is None:
        raise HTTPException(status_code=404, detail="No active library version")

    manifest = dict(active.manifest)
    manifest["library_version"] = str(manifest.get("version", ""))
    manifest["bundle_url"] = "/api/mobile/library/bundle"
    return manifest


@router.get("/bundle")
def mobile_library_bundle(
    request: Request,
    session: AuthSession = Depends(current_session),
) -> FileResponse:
    _ = session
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
