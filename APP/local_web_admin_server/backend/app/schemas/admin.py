from __future__ import annotations

from typing import Annotated, Literal

from pydantic import BaseModel, Field

from backend.app.schemas.auth import PasswordText, Username


DisplayName = Annotated[str, Field(min_length=1, max_length=100)]


class AdminCreateUserRequest(BaseModel):
    username: Username
    display_name: DisplayName
    password: PasswordText


class AdminUpdateUserRequest(BaseModel):
    display_name: DisplayName | None = None
    is_active: bool | None = None


class AdminResetPasswordRequest(BaseModel):
    password: PasswordText


class MobileRegistrationSettingRequest(BaseModel):
    allow_mobile_registration: bool


class MobileRegistrationSettingResponse(BaseModel):
    allow_mobile_registration: bool


class AdminSyncSummary(BaseModel):
    last_sync_at: str | None
    successful_sync_count: int
    failed_sync_count: int


class AdminUserResponse(BaseModel):
    id: str
    username: str
    display_name: str
    is_active: bool
    created_at: str
    updated_at: str
    active_device_count: int
    total_device_count: int
    sync_summary: AdminSyncSummary


class AdminUsersResponse(BaseModel):
    allow_mobile_registration: bool
    active_device_limit: int
    users: list[AdminUserResponse]


DeviceStatus = Literal["active", "inactive", "logged_out"]


class AdminDeviceResponse(BaseModel):
    id: str
    user_id: str
    username: str
    display_name: str
    device_name: str
    platform: str
    device_id_short: str
    last_seen_at: str
    session_expires_at: str | None
    status: DeviceStatus


class AdminDevicesResponse(BaseModel):
    active_device_limit: int
    devices: list[AdminDeviceResponse]


class AdminStatusResponse(BaseModel):
    status: str
