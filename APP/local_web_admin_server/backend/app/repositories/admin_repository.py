from __future__ import annotations

import sqlite3
from pathlib import Path
from uuid import uuid4

from backend.app.db.connection import open_connection, transaction
from backend.app.db.migrations import apply_auth_migrations
from backend.app.security.passwords import StoredPassword


class AdminRepository:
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

    def set_mobile_registration_allowed(self, allowed: bool, *, now: str) -> bool:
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
        return allowed

    def list_users(self, *, now: str) -> list[sqlite3.Row]:
        connection = open_connection(self._database_path)
        try:
            return connection.execute(
                """
                SELECT
                  users.id,
                  users.username,
                  users.display_name,
                  users.is_active,
                  users.created_at,
                  users.updated_at,
                  COUNT(devices.id) AS total_device_count,
                  COALESCE(
                    SUM(
                      CASE
                        WHEN devices.is_active = 1
                         AND EXISTS (
                           SELECT 1
                           FROM user_sessions
                           WHERE user_sessions.user_id = users.id
                             AND user_sessions.device_record_id = devices.id
                             AND user_sessions.revoked_at IS NULL
                             AND user_sessions.expires_at > ?
                         )
                        THEN 1
                        ELSE 0
                      END
                    ),
                    0
                  ) AS active_device_count,
                  sync_summary.last_sync_at,
                  COALESCE(sync_summary.successful_sync_count, 0) AS successful_sync_count,
                  COALESCE(sync_summary.failed_sync_count, 0) AS failed_sync_count
                FROM users
                LEFT JOIN devices ON devices.user_id = users.id
                LEFT JOIN (
                  SELECT
                    user_id,
                    MAX(finished_at) AS last_sync_at,
                    SUM(CASE WHEN status = 'success' THEN 1 ELSE 0 END)
                      AS successful_sync_count,
                    SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END)
                      AS failed_sync_count
                  FROM sync_logs
                  GROUP BY user_id
                ) AS sync_summary ON sync_summary.user_id = users.id
                GROUP BY users.id
                ORDER BY users.created_at DESC, users.username ASC
                """,
                (now,),
            ).fetchall()
        finally:
            connection.close()

    def get_user(self, user_id: str, *, now: str) -> sqlite3.Row | None:
        connection = open_connection(self._database_path)
        try:
            return connection.execute(
                """
                SELECT
                  users.id,
                  users.username,
                  users.display_name,
                  users.is_active,
                  users.created_at,
                  users.updated_at,
                  COUNT(devices.id) AS total_device_count,
                  COALESCE(
                    SUM(
                      CASE
                        WHEN devices.is_active = 1
                         AND EXISTS (
                           SELECT 1
                           FROM user_sessions
                           WHERE user_sessions.user_id = users.id
                             AND user_sessions.device_record_id = devices.id
                             AND user_sessions.revoked_at IS NULL
                             AND user_sessions.expires_at > ?
                         )
                        THEN 1
                        ELSE 0
                      END
                    ),
                    0
                  ) AS active_device_count,
                  sync_summary.last_sync_at,
                  COALESCE(sync_summary.successful_sync_count, 0) AS successful_sync_count,
                  COALESCE(sync_summary.failed_sync_count, 0) AS failed_sync_count
                FROM users
                LEFT JOIN devices ON devices.user_id = users.id
                LEFT JOIN (
                  SELECT
                    user_id,
                    MAX(finished_at) AS last_sync_at,
                    SUM(CASE WHEN status = 'success' THEN 1 ELSE 0 END)
                      AS successful_sync_count,
                    SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END)
                      AS failed_sync_count
                  FROM sync_logs
                  GROUP BY user_id
                ) AS sync_summary ON sync_summary.user_id = users.id
                WHERE users.id = ?
                GROUP BY users.id
                """,
                (now, user_id),
            ).fetchone()
        finally:
            connection.close()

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
        user = self.get_user(user_id, now=now)
        if user is None:
            raise LookupError(f"User not found after create: {user_id}")
        return user

    def update_user(
        self,
        *,
        user_id: str,
        display_name: str | None,
        is_active: bool | None,
        now: str,
    ) -> sqlite3.Row | None:
        current = self.get_user(user_id, now=now)
        if current is None:
            return None

        next_display_name = display_name if display_name is not None else current["display_name"]
        next_is_active = int(is_active) if is_active is not None else int(current["is_active"])
        with transaction(self._database_path) as connection:
            connection.execute(
                """
                UPDATE users
                SET display_name = ?, is_active = ?, updated_at = ?
                WHERE id = ?
                """,
                (next_display_name, next_is_active, now, user_id),
            )
            if is_active is False:
                self._revoke_all_sessions_for_user(connection, user_id=user_id, now=now)
        return self.get_user(user_id, now=now)

    def reset_password(self, *, user_id: str, credential: StoredPassword, now: str) -> bool:
        with transaction(self._database_path) as connection:
            existing = connection.execute(
                "SELECT id FROM users WHERE id = ?",
                (user_id,),
            ).fetchone()
            if existing is None:
                return False
            connection.execute(
                """
                UPDATE user_passwords
                SET password_hash = ?,
                    password_salt = ?,
                    password_algorithm = ?,
                    updated_at = ?
                WHERE user_id = ?
                """,
                (
                    credential.password_hash,
                    credential.password_salt,
                    credential.password_algorithm,
                    now,
                    user_id,
                ),
            )
            self._revoke_all_sessions_for_user(connection, user_id=user_id, now=now)
        return True

    def list_devices(self, *, now: str) -> list[sqlite3.Row]:
        connection = open_connection(self._database_path)
        try:
            return connection.execute(
                """
                SELECT
                  devices.id,
                  devices.user_id,
                  users.username,
                  users.display_name,
                  devices.device_id,
                  devices.device_name,
                  devices.platform,
                  devices.is_active,
                  devices.last_seen_at,
                  MAX(CASE WHEN user_sessions.revoked_at IS NULL THEN user_sessions.expires_at END)
                    AS session_expires_at,
                  COALESCE(
                    SUM(
                      CASE
                        WHEN user_sessions.revoked_at IS NULL
                         AND user_sessions.expires_at > ?
                        THEN 1
                        ELSE 0
                      END
                    ),
                    0
                  ) AS active_session_count,
                  MAX(user_sessions.revoked_at) AS last_revoked_at
                FROM devices
                JOIN users ON users.id = devices.user_id
                LEFT JOIN user_sessions ON user_sessions.device_record_id = devices.id
                GROUP BY devices.id
                ORDER BY devices.last_seen_at DESC, users.username ASC
                """,
                (now,),
            ).fetchall()
        finally:
            connection.close()

    def force_logout_device(self, *, device_record_id: str, now: str) -> bool:
        with transaction(self._database_path) as connection:
            device = connection.execute(
                "SELECT id FROM devices WHERE id = ?",
                (device_record_id,),
            ).fetchone()
            if device is None:
                return False
            connection.execute(
                """
                UPDATE user_sessions
                SET revoked_at = ?, updated_at = ?
                WHERE device_record_id = ? AND revoked_at IS NULL
                """,
                (now, now, device_record_id),
            )
            connection.execute(
                """
                UPDATE devices
                SET is_active = 0, updated_at = ?
                WHERE id = ?
                """,
                (now, device_record_id),
            )
            return True

    def _revoke_all_sessions_for_user(
        self,
        connection: sqlite3.Connection,
        *,
        user_id: str,
        now: str,
    ) -> None:
        connection.execute(
            """
            UPDATE user_sessions
            SET revoked_at = ?, updated_at = ?
            WHERE user_id = ? AND revoked_at IS NULL
            """,
            (now, now, user_id),
        )
        connection.execute(
            """
            UPDATE devices
            SET is_active = 0, updated_at = ?
            WHERE user_id = ?
            """,
            (now, user_id),
        )
