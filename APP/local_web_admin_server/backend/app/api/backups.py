from __future__ import annotations

from collections.abc import Callable
from pathlib import Path
import tempfile
from typing import TypeVar

from fastapi import APIRouter, Depends, File, Form, HTTPException, Request, UploadFile, status
from fastapi.responses import FileResponse

from backend.app.api.dependencies import require_local_admin_request
from backend.app.schemas.backups import (
    BackupCreateResponse,
    BackupRestoreResponse,
    BackupStatusResponse,
)
from backend.app.services.backup_service import BackupService, BackupServiceError


router = APIRouter(prefix="/backups", tags=["backups"])
T = TypeVar("T")


def _backup_service(request: Request) -> BackupService:
    return BackupService(request.app.state.settings)


def _call_service(callback: Callable[[], T]) -> T:
    try:
        return callback()
    except BackupServiceError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from exc


@router.get(
    "/status",
    response_model=BackupStatusResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def backup_status(service: BackupService = Depends(_backup_service)):
    return _call_service(service.status)


@router.post(
    "",
    response_model=BackupCreateResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_local_admin_request)],
)
def create_backup(service: BackupService = Depends(_backup_service)):
    return _call_service(service.create_backup)


@router.post(
    "/restore",
    response_model=BackupRestoreResponse,
    dependencies=[Depends(require_local_admin_request)],
)
async def restore_backup(
    request: Request,
    confirmation: str = Form(...),
    backup_file: UploadFile = File(...),
    service: BackupService = Depends(_backup_service),
):
    settings = request.app.state.settings
    temp_backup_path = await _copy_upload_to_restore_temp(
        backup_file,
        service.backup_dir,
        settings.max_backup_restore_bytes,
    )
    try:
        return _call_service(
            lambda: service.restore_backup_file(
                temp_backup_path,
                confirmation=confirmation,
            )
        )
    finally:
        temp_backup_path.unlink(missing_ok=True)


@router.get(
    "/{backup_name}",
    dependencies=[Depends(require_local_admin_request)],
)
def download_backup(
    backup_name: str,
    service: BackupService = Depends(_backup_service),
) -> FileResponse:
    backup_path = _call_service(lambda: service.backup_file_path(backup_name))
    return FileResponse(
        backup_path,
        media_type="application/zip",
        filename=backup_path.name,
    )


async def _copy_upload_to_restore_temp(
    upload: UploadFile,
    target_dir: Path,
    max_bytes: int,
) -> Path:
    target_dir.mkdir(parents=True, exist_ok=True)
    handle = tempfile.NamedTemporaryFile(
        delete=False,
        dir=target_dir,
        prefix=".restore_upload_",
        suffix=".zip",
    )
    temp_path = Path(handle.name)
    total_bytes = 0
    try:
        with handle:
            while True:
                chunk = await upload.read(1024 * 1024)
                if not chunk:
                    break
                total_bytes += len(chunk)
                if total_bytes > max_bytes:
                    raise HTTPException(
                        status_code=413,
                        detail=(
                            "Backup ZIP exceeds configured restore upload limit: "
                            f"maximum is {max_bytes} bytes."
                        ),
                    )
                handle.write(chunk)
    except Exception:
        temp_path.unlink(missing_ok=True)
        raise
    return temp_path
