from __future__ import annotations

import sqlite3
from datetime import UTC, datetime
from pathlib import Path
from uuid import uuid4

from backend.app.db.connection import open_connection, transaction
from backend.app.db.migrations import apply_auth_migrations
from backend.app.security.passwords import StoredPassword


class ActiveDeviceLimitExceeded(Exception):
    pass


class AuthRepository:
    def __init__(self, database_path: Path) -> None:
        self._database_path = database_path
        apply_auth_migrations(database_path)

    def is_mobile_registration_allowed(self) -> bool:
        connection = open_connection(self._database_path)
        try:
            row = connection.execute(
                "SELECT value FROM server_settings WHERE key = 'allow_mobile_registration'"
            ).fetchone()
        finally:
            connection.close()
        return row is not None and row["value"].lower() == "true"

    def set_mobile_registration_allowed(self, allowed: bool) -> None:
        now = _utc_now()
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                INSERT INTO server_settings (key, value, value_type, updated_at)
                VALUES ('allow_mobile_registration', ?, 'boolean', ?)
                ON CONFLICT(key) DO UPDATE SET
                  value = excluded.value,
                  value_type = excluded.value_type,
                  updated_at = excluded.updated_at
                """,
                ("true" if allowed else "false", now),
            )

    def create_user_with_password(
        self,
        *,
        username: str,
        display_name: str,
        credential: StoredPassword,
        now: str,
    ) -> sqlite3.Row:
        user_id = str(uuid4())
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                INSERT INTO users (id, username, display_name, created_at, updated_at, is_active)
                VALUES (?, ?, ?, ?, ?, 1)
                """,
                (user_id, username, display_name, now, now),
            )
            connection.execute(
                """
                INSERT INTO user_passwords (
                  user_id, password_hash, password_salt, password_algorithm, created_at, updated_at
                )
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (
                    user_id,
                    credential.password_hash,
                    credential.password_salt,
                    credential.password_algorithm,
                    now,
                    now,
                ),
            )
            return connection.execute(
                """
                SELECT id, username, display_name, created_at, updated_at, is_active
                FROM users
                WHERE id = ?
                """,
                (user_id,),
            ).fetchone()

    def get_user_with_password_by_username(self, username: str) -> sqlite3.Row | None:
        connection = open_connection(self._database_path)
        try:
            return connection.execute(
                """
                SELECT
                  users.id,
                  users.username,
                  users.display_name,
                  users.is_active,
                  user_passwords.password_hash,
                  user_passwords.password_salt,
                  user_passwords.password_algorithm
                FROM users
                JOIN user_passwords ON user_passwords.user_id = users.id
                WHERE users.username = ?
                """,
                (username,),
            ).fetchone()
        finally:
            connection.close()

    def deactivate_expired_devices(self, *, user_id: str, now: str) -> None:
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                UPDATE devices
                SET is_active = 0, updated_at = ?
                WHERE user_id = ?
                  AND is_active = 1
                  AND NOT EXISTS (
                    SELECT 1
                    FROM user_sessions
                    WHERE user_sessions.user_id = devices.user_id
                      AND user_sessions.device_record_id = devices.id
                      AND user_sessions.revoked_at IS NULL
                      AND user_sessions.expires_at > ?
                  )
                """,
                (now, user_id, now),
            )

    def active_device_count(self, user_id: str) -> int:
        connection = open_connection(self._database_path)
        try:
            row = connection.execute(
                """
                SELECT COUNT(*) AS active_count
                FROM devices
                WHERE user_id = ? AND is_active = 1
                """,
                (user_id,),
            ).fetchone()
        finally:
            connection.close()
        return int(row["active_count"])

    def get_device_by_external_id(self, *, user_id: str, device_id: str) -> sqlite3.Row | None:
        connection = open_connection(self._database_path)
        try:
            return connection.execute(
                """
                SELECT id, user_id, device_id, device_name, platform, is_active
                FROM devices
                WHERE user_id = ? AND device_id = ?
                """,
                (user_id, device_id),
            ).fetchone()
        finally:
            connection.close()

    def create_session_for_device(
        self,
        *,
        user_id: str,
        device_id: str,
        device_name: str,
        platform: str,
        token_hash: str,
        now: str,
        expires_at: str,
        active_device_limit: int,
    ) -> tuple[sqlite3.Row, int]:
        connection = open_connection(self._database_path)
        try:
            connection.execute("BEGIN IMMEDIATE")
            connection.execute(
                """
                UPDATE devices
                SET is_active = 0, updated_at = ?
                WHERE user_id = ?
                  AND is_active = 1
                  AND NOT EXISTS (
                    SELECT 1
                    FROM user_sessions
                    WHERE user_sessions.user_id = devices.user_id
                      AND user_sessions.device_record_id = devices.id
                      AND user_sessions.revoked_at IS NULL
                      AND user_sessions.expires_at > ?
                  )
                """,
                (now, user_id, now),
            )
            existing = connection.execute(
                """
                SELECT id, is_active
                FROM devices
                WHERE user_id = ? AND device_id = ?
                """,
                (user_id, device_id),
            ).fetchone()
            active_count = _active_device_count(connection, user_id)
            existing_device_active = bool(existing and existing["is_active"])
            if not existing_device_active and active_count >= active_device_limit:
                raise ActiveDeviceLimitExceeded

            if existing:
                device_record_id = existing["id"]
                connection.execute(
                    """
                    UPDATE devices
                    SET device_name = ?, platform = ?, is_active = 1, last_seen_at = ?, updated_at = ?
                    WHERE id = ?
                    """,
                    (device_name, platform, now, now, device_record_id),
                )
            else:
                device_record_id = str(uuid4())
                connection.execute(
                    """
                    INSERT INTO devices (
                      id, user_id, device_id, device_name, platform, is_active,
                      last_seen_at, created_at, updated_at
                    )
                    VALUES (?, ?, ?, ?, ?, 1, ?, ?, ?)
                    """,
                    (
                        device_record_id,
                        user_id,
                        device_id,
                        device_name,
                        platform,
                        now,
                        now,
                        now,
                    ),
                )

            connection.execute(
                """
                UPDATE user_sessions
                SET revoked_at = ?, updated_at = ?
                WHERE user_id = ? AND device_record_id = ? AND revoked_at IS NULL
                """,
                (now, now, user_id, device_record_id),
            )
            connection.execute(
                """
                INSERT INTO user_sessions (
                  id, user_id, device_record_id, session_token_hash,
                  created_at, updated_at, expires_at, revoked_at, last_seen_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, NULL, ?)
                """,
                (str(uuid4()), user_id, device_record_id, token_hash, now, now, expires_at, now),
            )
            device = connection.execute(
                """
                SELECT id, user_id, device_id, device_name, platform, is_active
                FROM devices
                WHERE id = ?
                """,
                (device_record_id,),
            ).fetchone()
            active_count = _active_device_count(connection, user_id)
            connection.commit()
            return device, active_count
        except Exception:
            connection.rollback()
            raise
        finally:
            connection.close()

    def upsert_active_device(
        self,
        *,
        user_id: str,
        device_id: str,
        device_name: str,
        platform: str,
        now: str,
    ) -> sqlite3.Row:
        with transaction(self._database_path) as connection:
            existing = connection.execute(
                """
                SELECT id
                FROM devices
                WHERE user_id = ? AND device_id = ?
                """,
                (user_id, device_id),
            ).fetchone()
            if existing:
                device_record_id = existing["id"]
                connection.execute(
                    """
                    UPDATE devices
                    SET device_name = ?, platform = ?, is_active = 1, last_seen_at = ?, updated_at = ?
                    WHERE id = ?
                    """,
                    (device_name, platform, now, now, device_record_id),
                )
            else:
                device_record_id = str(uuid4())
                connection.execute(
                    """
                    INSERT INTO devices (
                      id, user_id, device_id, device_name, platform, is_active,
                      last_seen_at, created_at, updated_at
                    )
                    VALUES (?, ?, ?, ?, ?, 1, ?, ?, ?)
                    """,
                    (
                        device_record_id,
                        user_id,
                        device_id,
                        device_name,
                        platform,
                        now,
                        now,
                        now,
                    ),
                )
            return connection.execute(
                """
                SELECT id, user_id, device_id, device_name, platform, is_active
                FROM devices
                WHERE id = ?
                """,
                (device_record_id,),
            ).fetchone()

    def revoke_sessions_for_device(self, *, user_id: str, device_record_id: str, now: str) -> None:
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                UPDATE user_sessions
                SET revoked_at = ?, updated_at = ?
                WHERE user_id = ? AND device_record_id = ? AND revoked_at IS NULL
                """,
                (now, now, user_id, device_record_id),
            )

    def create_session(
        self,
        *,
        user_id: str,
        device_record_id: str,
        token_hash: str,
        now: str,
        expires_at: str,
    ) -> str:
        session_id = str(uuid4())
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                INSERT INTO user_sessions (
                  id, user_id, device_record_id, session_token_hash,
                  created_at, updated_at, expires_at, revoked_at, last_seen_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, NULL, ?)
                """,
                (session_id, user_id, device_record_id, token_hash, now, now, expires_at, now),
            )
        return session_id

    def get_session_by_token_hash(self, token_hash: str) -> sqlite3.Row | None:
        connection = open_connection(self._database_path)
        try:
            return connection.execute(
                """
                SELECT
                  user_sessions.id AS session_id,
                  user_sessions.user_id,
                  user_sessions.device_record_id,
                  user_sessions.expires_at,
                  user_sessions.revoked_at,
                  users.username,
                  users.display_name,
                  users.is_active AS user_is_active,
                  devices.device_id,
                  devices.device_name,
                  devices.platform,
                  devices.is_active AS device_is_active
                FROM user_sessions
                JOIN users ON users.id = user_sessions.user_id
                JOIN devices ON devices.id = user_sessions.device_record_id
                WHERE user_sessions.session_token_hash = ?
                """,
                (token_hash,),
            ).fetchone()
        finally:
            connection.close()

    def refresh_session(
        self,
        *,
        session_id: str,
        device_record_id: str,
        now: str,
        expires_at: str,
    ) -> None:
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                UPDATE user_sessions
                SET expires_at = ?, last_seen_at = ?, updated_at = ?
                WHERE id = ?
                """,
                (expires_at, now, now, session_id),
            )
            connection.execute(
                """
                UPDATE devices
                SET is_active = 1, last_seen_at = ?, updated_at = ?
                WHERE id = ?
                """,
                (now, now, device_record_id),
            )

    def revoke_session_and_deactivate_device(
        self,
        *,
        session_id: str,
        device_record_id: str,
        now: str,
    ) -> None:
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                UPDATE user_sessions
                SET revoked_at = ?, updated_at = ?
                WHERE id = ? AND revoked_at IS NULL
                """,
                (now, now, session_id),
            )
            connection.execute(
                """
                UPDATE devices
                SET is_active = 0, updated_at = ?
                WHERE id = ?
                """,
                (now, device_record_id),
            )

    def force_logout_device(self, *, user_id: str, device_id: str, now: str) -> bool:
        with transaction(self._database_path) as connection:
            device = connection.execute(
                """
                SELECT id
                FROM devices
                WHERE user_id = ? AND device_id = ?
                """,
                (user_id, device_id),
            ).fetchone()
            if device is None:
                return False

            connection.execute(
                """
                UPDATE user_sessions
                SET revoked_at = ?, updated_at = ?
                WHERE user_id = ? AND device_record_id = ? AND revoked_at IS NULL
                """,
                (now, now, user_id, device["id"]),
            )
            connection.execute(
                """
                UPDATE devices
                SET is_active = 0, updated_at = ?
                WHERE id = ?
                """,
                (now, device["id"]),
            )
            return True


def _utc_now() -> str:
    return datetime.now(UTC).isoformat()


def _active_device_count(connection: sqlite3.Connection, user_id: str) -> int:
    row = connection.execute(
        """
        SELECT COUNT(*) AS active_count
        FROM devices
        WHERE user_id = ? AND is_active = 1
        """,
        (user_id,),
    ).fetchone()
    return int(row["active_count"])
