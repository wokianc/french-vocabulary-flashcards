from __future__ import annotations

from typing import Annotated

from pydantic import BaseModel, Field

from backend.app.schemas.identifiers import UserId


Username = Annotated[str, Field(min_length=1, max_length=64, pattern=r"^[A-Za-z0-9_.-]+$")]
PasswordText = Annotated[str, Field(min_length=8, max_length=256)]
DeviceId = Annotated[str, Field(min_length=1, max_length=128)]
DeviceName = Annotated[str, Field(min_length=1, max_length=128)]
Platform = Annotated[str, Field(min_length=1, max_length=32)]


class RegisterRequest(BaseModel):
    username: Username
    display_name: Annotated[str | None, Field(max_length=100)] = None
    password: PasswordText
    device_id: DeviceId
    device_name: DeviceName
    platform: Platform


class LoginRequest(BaseModel):
    username: Username
    password: PasswordText
    device_id: DeviceId
    device_name: DeviceName
    platform: Platform


class AuthTokenResponse(BaseModel):
    user_id: UserId
    username: str
    display_name: str
    session_token: str
    expires_at: str
    active_device_count: int
    active_device_limit: int


class SessionResponse(BaseModel):
    user_id: UserId
    username: str
    display_name: str
    device_id: str
    device_name: str
    platform: str
    expires_at: str
    active_device_count: int
    active_device_limit: int
    is_active: bool
