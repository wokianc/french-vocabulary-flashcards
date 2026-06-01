from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, Request

from backend.app.api.dependencies import auth_service, bearer_token
from backend.app.repositories.sync_repository import SyncRepository
from backend.app.schemas.sync import SyncFullRequest, SyncFullResponse, SyncPullResponse, SyncPushRequest, SyncPushResponse
from backend.app.services.auth_service import AuthService
from backend.app.services.sync_service import SyncService, SyncServiceError


router = APIRouter(prefix="/sync", tags=["sync"])


def sync_service(request: Request, service: AuthService = Depends(auth_service)) -> SyncService:
    return SyncService(
        auth_service=service,
        sync_repository=SyncRepository(request.app.state.settings.database_path),
    )


@router.post("/push", response_model=SyncPushResponse)
def push_changes(
    request_body: SyncPushRequest,
    bearer_value: str = Depends(bearer_token),
    service: SyncService = Depends(sync_service),
) -> SyncPushResponse:
    return _call_sync_service(lambda: service.push(credential=bearer_value, request=request_body))


@router.get("/pull", response_model=SyncPullResponse)
def pull_changes(
    since: str | None = None,
    bearer_value: str = Depends(bearer_token),
    service: SyncService = Depends(sync_service),
) -> SyncPullResponse:
    return _call_sync_service(lambda: service.pull(credential=bearer_value, since=since))


@router.post("/full", response_model=SyncFullResponse)
def full_sync(
    request_body: SyncFullRequest,
    bearer_value: str = Depends(bearer_token),
    service: SyncService = Depends(sync_service),
) -> SyncFullResponse:
    return _call_sync_service(lambda: service.full(credential=bearer_value, request=request_body))


def _call_sync_service(callback):
    try:
        return callback()
    except SyncServiceError as exc:
        headers = {"WWW-Authenticate": "Bearer"} if exc.status_code == 401 else None
        raise HTTPException(status_code=exc.status_code, detail=exc.detail, headers=headers) from exc
