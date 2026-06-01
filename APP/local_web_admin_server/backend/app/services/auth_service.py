from __future__ import annotations

import sqlite3
from dataclasses import dataclass
from datetime import UTC, datetime, timedelta
from http import HTTPStatus

from backend.app.repositories.auth_repository import ActiveDeviceLimitExceeded, AuthRepository
from backend.app.schemas.auth import LoginRequest, RegisterRequest
from backend.app.security.passwords import hash_password, verify_password
from backend.app.security.tokens import create_session_token, hash_session_token


SESSION_TTL_DAYS = 30
ACTIVE_DEVICE_LIMIT = 3


class AuthServiceError(Exception):
    def __init__(self, status_code: int, detail: str) -> None:
        self.status_code = status_code
        self.detail = detail
        super().__init__(detail)


@dataclass(frozen=True)
class AuthToken:
    user_id: str
    username: str
    display_name: str
    session_token: str
    expires_at: str
    active_device_count: int
    active_device_limit: int = ACTIVE_DEVICE_LIMIT


@dataclass(frozen=True)
class AuthSession:
    user_id: str
    username: str
    display_name: str
    device_id: str
    device_name: str
    platform: str
    expires_at: str
    active_device_count: int
    is_active: bool
    session_id: str
    device_record_id: str
    active_device_limit: int = ACTIVE_DEVICE_LIMIT


class AuthService:
    def __init__(self, repository: AuthRepository) -> None:
        self._repository = repository

    def register(self, request: RegisterRequest) -> AuthToken:
        if not self._repository.is_mobile_registration_allowed():
            raise AuthServiceError(HTTPStatus.FORBIDDEN, "Mobile registration is disabled")

        now = _now()
        hashed_credential = hash_password(request.password)
        display_name = request.display_name or request.username
        try:
            user = self._repository.create_user_with_password(
                username=request.username,
                display_name=display_name,
                credential=hashed_credential,
                now=now,
            )
        except sqlite3.IntegrityError as exc:
            raise AuthServiceError(HTTPStatus.CONFLICT, "Username is unavailable") from exc

        return self._create_session_for_device(
            user=user,
            device_id=request.device_id,
            device_name=request.device_name,
            platform=request.platform,
        )

    def login(self, request: LoginRequest) -> AuthToken:
        user = self._repository.get_user_with_password_by_username(request.username)
        if not user or not user["is_active"]:
            raise AuthServiceError(HTTPStatus.UNAUTHORIZED, "Invalid username or password")

        password_matches = verify_password(
            request.password,
            user["password_hash"],
            user["password_salt"],
            user["password_algorithm"],
        )
        if not password_matches:
            raise AuthServiceError(HTTPStatus.UNAUTHORIZED, "Invalid username or password")

        return self._create_session_for_device(
            user=user,
            device_id=request.device_id,
            device_name=request.device_name,
            platform=request.platform,
        )

    def refresh(self, token: str) -> AuthSession:
        session = self.require_session(token)
        expires_at = _expires_at()
        now = _now()
        self._repository.refresh_session(
            session_id=session.session_id,
            device_record_id=session.device_record_id,
            now=now,
            expires_at=expires_at,
        )
        return self.require_session(token)

    def require_session(self, token: str) -> AuthSession:
        row = self._repository.get_session_by_token_hash(hash_session_token(token))
        if row is None or row["revoked_at"] is not None:
            raise AuthServiceError(HTTPStatus.UNAUTHORIZED, "Invalid or expired session")

        now = datetime.now(UTC)
        expires_at = _parse_datetime(row["expires_at"])
        if expires_at <= now or not row["user_is_active"] or not row["device_is_active"]:
            self._repository.deactivate_expired_devices(user_id=row["user_id"], now=_now())
            raise AuthServiceError(HTTPStatus.UNAUTHORIZED, "Invalid or expired session")

        active_count = self._repository.active_device_count(row["user_id"])
        return AuthSession(
            user_id=row["user_id"],
            username=row["username"],
            display_name=row["display_name"],
            device_id=row["device_id"],
            device_name=row["device_name"],
            platform=row["platform"],
            expires_at=row["expires_at"],
            active_device_count=active_count,
            is_active=True,
            session_id=row["session_id"],
            device_record_id=row["device_record_id"],
        )

    def logout(self, token: str) -> None:
        session = self.require_session(token)
        self._repository.revoke_session_and_deactivate_device(
            session_id=session.session_id,
            device_record_id=session.device_record_id,
            now=_now(),
        )

    def force_logout_device(self, *, user_id: str, device_id: str) -> None:
        logged_out = self._repository.force_logout_device(
            user_id=user_id,
            device_id=device_id,
            now=_now(),
        )
        if not logged_out:
            raise AuthServiceError(HTTPStatus.NOT_FOUND, "Device was not found")

    def _create_session_for_device(
        self,
        *,
        user: sqlite3.Row,
        device_id: str,
        device_name: str,
        platform: str,
    ) -> AuthToken:
        now = _now()
        session_secret = create_session_token()
        expires_at = _expires_at()
        try:
            _device, active_device_count = self._repository.create_session_for_device(
                user_id=user["id"],
                device_id=device_id,
                device_name=device_name,
                platform=platform,
                token_hash=hash_session_token(session_secret),
                now=now,
                expires_at=expires_at,
                active_device_limit=ACTIVE_DEVICE_LIMIT,
            )
        except ActiveDeviceLimitExceeded as exc:
            raise AuthServiceError(
                HTTPStatus.FORBIDDEN,
                "Active device limit exceeded",
            ) from exc
        return AuthToken(
            user["id"],
            user["username"],
            user["display_name"],
            session_secret,
            expires_at,
            active_device_count,
        )


def _now() -> str:
    return datetime.now(UTC).isoformat()


def _expires_at() -> str:
    return (datetime.now(UTC) + timedelta(days=SESSION_TTL_DAYS)).isoformat()


def _parse_datetime(value: str) -> datetime:
    parsed = datetime.fromisoformat(value)
    if parsed.tzinfo is None:
        return parsed.replace(tzinfo=UTC)
    return parsed.astimezone(UTC)
