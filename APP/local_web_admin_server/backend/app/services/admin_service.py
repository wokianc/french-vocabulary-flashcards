from __future__ import annotations

import sqlite3
from dataclasses import dataclass
from datetime import UTC, datetime
from http import HTTPStatus

from backend.app.repositories.admin_repository import AdminRepository
from backend.app.schemas.admin import (
    AdminCreateUserRequest,
    AdminDeviceResponse,
    AdminDevicesResponse,
    AdminResetPasswordRequest,
    AdminSyncSummary,
    AdminUpdateUserRequest,
    AdminUserResponse,
    AdminUsersResponse,
)
from backend.app.security.passwords import hash_password
from backend.app.services.auth_service import ACTIVE_DEVICE_LIMIT


class AdminServiceError(Exception):
    def __init__(self, status_code: int, detail: str) -> None:
        self.status_code = status_code
        self.detail = detail
        super().__init__(detail)


@dataclass(frozen=True)
class MobileRegistrationSetting:
    allow_mobile_registration: bool


class AdminService:
    def __init__(self, repository: AdminRepository) -> None:
        self._repository = repository

    def list_users(self) -> AdminUsersResponse:
        return AdminUsersResponse(
            allow_mobile_registration=self._repository.is_mobile_registration_allowed(),
            active_device_limit=ACTIVE_DEVICE_LIMIT,
            users=[_user_response(row) for row in self._repository.list_users(now=_now())],
        )

    def create_user(self, request: AdminCreateUserRequest) -> AdminUserResponse:
        try:
            user = self._repository.create_user_with_password(
                username=request.username,
                display_name=request.display_name,
                credential=hash_password(request.password),
                now=_now(),
            )
        except sqlite3.IntegrityError as exc:
            raise AdminServiceError(HTTPStatus.CONFLICT, "Username is unavailable") from exc
        return _user_response(user)

    def update_user(self, user_id: str, request: AdminUpdateUserRequest) -> AdminUserResponse:
        if request.display_name is None and request.is_active is None:
            raise AdminServiceError(
                HTTPStatus.BAD_REQUEST,
                "Provide display_name or is_active to update",
            )

        user = self._repository.update_user(
            user_id=user_id,
            display_name=request.display_name,
            is_active=request.is_active,
            now=_now(),
        )
        if user is None:
            raise AdminServiceError(HTTPStatus.NOT_FOUND, "User was not found")
        return _user_response(user)

    def reset_password(self, user_id: str, request: AdminResetPasswordRequest) -> None:
        reset = self._repository.reset_password(
            user_id=user_id,
            credential=hash_password(request.password),
            now=_now(),
        )
        if not reset:
            raise AdminServiceError(HTTPStatus.NOT_FOUND, "User was not found")

    def get_mobile_registration_setting(self) -> MobileRegistrationSetting:
        return MobileRegistrationSetting(
            allow_mobile_registration=self._repository.is_mobile_registration_allowed()
        )

    def set_mobile_registration_setting(self, allowed: bool) -> MobileRegistrationSetting:
        return MobileRegistrationSetting(
            allow_mobile_registration=self._repository.set_mobile_registration_allowed(
                allowed,
                now=_now(),
            )
        )

    def list_devices(self) -> AdminDevicesResponse:
        now = _now()
        return AdminDevicesResponse(
            active_device_limit=ACTIVE_DEVICE_LIMIT,
            devices=[_device_response(row) for row in self._repository.list_devices(now=now)],
        )

    def force_logout_device(self, device_record_id: str) -> None:
        logged_out = self._repository.force_logout_device(
            device_record_id=device_record_id,
            now=_now(),
        )
        if not logged_out:
            raise AdminServiceError(HTTPStatus.NOT_FOUND, "Device was not found")


def _user_response(row: sqlite3.Row) -> AdminUserResponse:
    return AdminUserResponse(
        id=row["id"],
        username=row["username"],
        display_name=row["display_name"],
        is_active=bool(row["is_active"]),
        created_at=row["created_at"],
        updated_at=row["updated_at"],
        active_device_count=int(row["active_device_count"]),
        total_device_count=int(row["total_device_count"]),
        sync_summary=AdminSyncSummary(
            last_sync_at=row["last_sync_at"],
            successful_sync_count=int(row["successful_sync_count"]),
            failed_sync_count=int(row["failed_sync_count"]),
        ),
    )


def _device_response(row: sqlite3.Row) -> AdminDeviceResponse:
    return AdminDeviceResponse(
        id=row["id"],
        user_id=row["user_id"],
        username=row["username"],
        display_name=row["display_name"],
        device_name=row["device_name"],
        platform=row["platform"],
        device_id_short=_short_fingerprint(row["device_id"]),
        last_seen_at=row["last_seen_at"],
        session_expires_at=row["session_expires_at"],
        status=_device_status(row),
    )


def _device_status(row: sqlite3.Row) -> str:
    if bool(row["is_active"]) and int(row["active_session_count"]) > 0:
        return "active"
    if row["last_revoked_at"] is not None or not bool(row["is_active"]):
        return "logged_out"
    return "inactive"


def _short_fingerprint(device_id: str) -> str:
    if len(device_id) <= 8:
        return device_id
    return f"{device_id[:4]}...{device_id[-4:]}"


def _now() -> str:
    return datetime.now(UTC).isoformat()
