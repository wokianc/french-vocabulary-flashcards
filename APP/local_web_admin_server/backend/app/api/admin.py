from __future__ import annotations

from collections.abc import Callable
from typing import TypeVar

from fastapi import APIRouter, Depends, HTTPException, Request, status

from backend.app.api.dependencies import require_local_admin_request
from backend.app.repositories.admin_repository import AdminRepository
from backend.app.schemas.admin import (
    AdminCreateUserRequest,
    AdminDevicesResponse,
    AdminResetPasswordRequest,
    AdminStatusResponse,
    AdminUpdateUserRequest,
    AdminUserResponse,
    AdminUsersResponse,
    MobileRegistrationSettingRequest,
    MobileRegistrationSettingResponse,
)
from backend.app.security.network_boundary import ensure_admin_session_token
from backend.app.services.admin_service import AdminService, AdminServiceError


router = APIRouter()
T = TypeVar("T")


def _admin_service(request: Request) -> AdminService:
    settings = request.app.state.settings
    return AdminService(AdminRepository(settings.database_path))


def _call_service(callback: Callable[[], T]) -> T:
    try:
        return callback()
    except AdminServiceError as exc:
        raise HTTPException(status_code=exc.status_code, detail=exc.detail) from exc


@router.get(
    "/admin/session",
    dependencies=[Depends(require_local_admin_request)],
)
def admin_session(request: Request) -> dict[str, str]:
    token = ensure_admin_session_token(request)
    return {
        "status": "ready",
        "session_token": token,
        "csrf_token": token,
        "access": "localhost_admin_session",
    }


@router.get(
    "/admin/users",
    response_model=AdminUsersResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def list_users(service: AdminService = Depends(_admin_service)):
    return _call_service(service.list_users)


@router.post(
    "/admin/users",
    response_model=AdminUserResponse,
    status_code=status.HTTP_201_CREATED,
    dependencies=[Depends(require_local_admin_request)],
)
def create_user(
    request_body: AdminCreateUserRequest,
    service: AdminService = Depends(_admin_service),
):
    return _call_service(lambda: service.create_user(request_body))


@router.patch(
    "/admin/users/{user_id}",
    response_model=AdminUserResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def update_user(
    user_id: str,
    request_body: AdminUpdateUserRequest,
    service: AdminService = Depends(_admin_service),
):
    return _call_service(lambda: service.update_user(user_id, request_body))


@router.post(
    "/admin/users/{user_id}/reset-password",
    response_model=AdminStatusResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def reset_password(
    user_id: str,
    request_body: AdminResetPasswordRequest,
    service: AdminService = Depends(_admin_service),
):
    _call_service(lambda: service.reset_password(user_id, request_body))
    return AdminStatusResponse(status="password_reset")


@router.get(
    "/admin/settings/mobile-registration",
    response_model=MobileRegistrationSettingResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def get_mobile_registration_setting(service: AdminService = Depends(_admin_service)):
    return _call_service(service.get_mobile_registration_setting)


@router.put(
    "/admin/settings/mobile-registration",
    response_model=MobileRegistrationSettingResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def set_mobile_registration_setting(
    request_body: MobileRegistrationSettingRequest,
    service: AdminService = Depends(_admin_service),
):
    return _call_service(
        lambda: service.set_mobile_registration_setting(
            request_body.allow_mobile_registration
        )
    )


@router.get(
    "/admin/devices",
    response_model=AdminDevicesResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def list_devices(service: AdminService = Depends(_admin_service)):
    return _call_service(service.list_devices)


@router.post(
    "/admin/devices/{device_record_id}/force-logout",
    response_model=AdminStatusResponse,
    dependencies=[Depends(require_local_admin_request)],
)
def force_logout_device(
    device_record_id: str,
    service: AdminService = Depends(_admin_service),
):
    _call_service(lambda: service.force_logout_device(device_record_id))
    return AdminStatusResponse(status="logged_out")
