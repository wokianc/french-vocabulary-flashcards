from __future__ import annotations

from fastapi import APIRouter, Depends, Request, Response

from backend.app.api.dependencies import auth_service, bearer_token, call_auth_service
from backend.app.schemas.auth import (
    AuthTokenResponse,
    LoginRequest,
    RegisterRequest,
    SessionResponse,
)
from backend.app.security.rate_limit import check_auth_rate_limit
from backend.app.services.auth_service import AuthService


router = APIRouter()


@router.post("/auth/register", response_model=AuthTokenResponse, status_code=201)
def register(
    request: Request,
    request_body: RegisterRequest,
    service: AuthService = Depends(auth_service),
):
    check_auth_rate_limit(request, action="register", account_key=request_body.username)
    return call_auth_service(lambda: service.register(request_body))


@router.post("/auth/login", response_model=AuthTokenResponse)
def login(
    request: Request,
    request_body: LoginRequest,
    service: AuthService = Depends(auth_service),
):
    check_auth_rate_limit(request, action="login", account_key=request_body.username)
    return call_auth_service(lambda: service.login(request_body))


@router.post("/auth/logout", status_code=204)
def logout(
    token: str = Depends(bearer_token),
    service: AuthService = Depends(auth_service),
) -> Response:
    call_auth_service(lambda: service.logout(token))
    return Response(status_code=204)


@router.post("/auth/refresh", response_model=SessionResponse)
def refresh(
    token: str = Depends(bearer_token),
    service: AuthService = Depends(auth_service),
):
    return call_auth_service(lambda: service.refresh(token))


@router.get("/auth/session", response_model=SessionResponse)
def session(
    token: str = Depends(bearer_token),
    service: AuthService = Depends(auth_service),
):
    return call_auth_service(lambda: service.refresh(token))
