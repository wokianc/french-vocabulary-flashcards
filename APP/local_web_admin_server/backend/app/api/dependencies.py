from __future__ import annotations

from collections.abc import Callable
from typing import TypeVar

from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from backend.app.repositories.auth_repository import AuthRepository
from backend.app.security.network_boundary import (
    ADMIN_LOCALHOST_ONLY_DETAIL,
    ADMIN_LOCAL_ORIGIN_ONLY_DETAIL,
    is_same_machine_admin_origin,
    is_loopback_client,
)
from backend.app.services.auth_service import AuthService, AuthServiceError, AuthSession


bearer_scheme = HTTPBearer(auto_error=False)
T = TypeVar("T")


def auth_service(request: Request) -> AuthService:
    settings = request.app.state.settings
    return AuthService(AuthRepository(settings.database_path))


def bearer_token(
    credentials: HTTPAuthorizationCredentials | None = Depends(bearer_scheme),
) -> str:
    if credentials is None or credentials.scheme.lower() != "bearer":
        raise HTTPException(
            status_code=401,
            detail="Missing bearer token",
            headers={"WWW-Authenticate": "Bearer"},
        )
    return credentials.credentials


def call_auth_service(callback: Callable[[], T]) -> T:
    try:
        return callback()
    except AuthServiceError as exc:
        headers = {"WWW-Authenticate": "Bearer"} if exc.status_code == 401 else None
        raise HTTPException(
            status_code=exc.status_code,
            detail=exc.detail,
            headers=headers,
        ) from exc


def current_session(
    token: str = Depends(bearer_token),
    service: AuthService = Depends(auth_service),
) -> AuthSession:
    # W04 requires successful server connections to refresh the 30-day session.
    return call_auth_service(lambda: service.refresh(token))


def require_local_admin_request(request: Request) -> None:
    client_host = request.client.host if request.client else ""
    if not is_loopback_client(client_host):
        raise HTTPException(
            status_code=403,
            detail=ADMIN_LOCALHOST_ONLY_DETAIL,
        )
    if not is_same_machine_admin_origin(request):
        raise HTTPException(
            status_code=403,
            detail=ADMIN_LOCAL_ORIGIN_ONLY_DETAIL,
        )
