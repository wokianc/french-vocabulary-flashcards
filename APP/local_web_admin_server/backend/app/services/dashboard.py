from __future__ import annotations

from datetime import UTC, datetime
from pathlib import Path
import sqlite3

from backend.app.config import ServerSettings
from backend.app.db.connection import open_connection
from backend.app.db.migrations import initialize_database
from backend.app.schemas.dashboard import (
    DashboardLibraryStatus,
    DashboardServerStatus,
    DashboardSyncStatus,
    DashboardUserStatus,
    DashboardValidationIssue,
    DashboardValidationStatus,
    ServerDashboardResponse,
    ServerLogsResponse,
)
from backend.app.services.auth_service import ACTIVE_DEVICE_LIMIT
from backend.app.services.discovery import DiscoveryStatus
from backend.app.services.network import build_lan_url, build_manual_connection_url
from backend.app.services.runtime_limits import runtime_limits_from_settings
from backend.app.services.server_logging import (
    list_installer_logs,
    read_recent_server_logs,
    server_log_path,
)


class DashboardService:
    def __init__(self, settings: ServerSettings) -> None:
        self._settings = settings
        initialize_database(settings)

    def status(self, discovery_status: DiscoveryStatus) -> ServerDashboardResponse:
        now = datetime.now(UTC).isoformat()
        connection = open_connection(self._settings.database_path)
        try:
            return ServerDashboardResponse(
                server=_server_status(self._settings, discovery_status),
                library=_library_status(connection, self._settings.data_dir),
                users=_user_status(connection, now),
                sync=_sync_status(connection),
                validation=_validation_status(connection),
            )
        finally:
            connection.close()

    def logs(self) -> ServerLogsResponse:
        return ServerLogsResponse(
            server_log_path=str(server_log_path(self._settings)),
            installer_log_directory=str(self._settings.installer_log_dir),
            entries=read_recent_server_logs(self._settings),
            installer_logs=list_installer_logs(self._settings),
        )


def _server_status(
    settings: ServerSettings,
    discovery_status: DiscoveryStatus,
) -> DashboardServerStatus:
    lan_url = build_lan_url(settings, discovery_status.lan_ip)
    return DashboardServerStatus(
        status="ok",
        server_name=settings.app_name,
        version=settings.version,
        local_url=settings.local_url,
        lan_url=lan_url,
        manual_connection_url=build_manual_connection_url(settings),
        mdns_status=discovery_status.status,
        mdns_enabled=discovery_status.enabled,
        bind_warning=settings.bind_warning,
        runtime_limits=runtime_limits_from_settings(settings),
    )


def _library_status(
    connection: sqlite3.Connection,
    data_dir: Path,
) -> DashboardLibraryStatus:
    row = connection.execute(
        """
        SELECT
            library_versions.version,
            library_versions.bundle_path,
            library_versions.group_count,
            library_versions.card_count,
            library_versions.asset_count,
            library_versions.created_at
        FROM libraries
        JOIN library_versions ON library_versions.id = libraries.active_version_id
        WHERE libraries.id = (
            SELECT value
            FROM server_settings
            WHERE key = 'active_library_id'
        )
        """
    ).fetchone()

    if row is None:
        return DashboardLibraryStatus(
            has_active_library=False,
            library_version="not_built",
            last_build_time=None,
            group_count=0,
            card_count=0,
            media_count=0,
            bundle_status="not_built",
        )

    bundle_path = data_dir / str(row["bundle_path"])
    bundle_available = bundle_path.is_file()
    return DashboardLibraryStatus(
        has_active_library=True,
        library_version=str(row["version"]),
        last_build_time=row["created_at"],
        group_count=int(row["group_count"]),
        card_count=int(row["card_count"]),
        media_count=int(row["asset_count"]),
        bundle_status="available" if bundle_available else "missing",
    )


def _user_status(connection: sqlite3.Connection, now: str) -> DashboardUserStatus:
    user_count = _count(connection, "SELECT COUNT(*) FROM users")
    active_device_count = _count(
        connection,
        """
        SELECT COUNT(*)
        FROM devices
        WHERE devices.is_active = 1
          AND EXISTS (
            SELECT 1
            FROM user_sessions
            WHERE user_sessions.device_record_id = devices.id
              AND user_sessions.revoked_at IS NULL
              AND user_sessions.expires_at > ?
          )
        """,
        (now,),
    )
    return DashboardUserStatus(
        user_count=user_count,
        active_device_count=active_device_count,
        active_device_limit=ACTIVE_DEVICE_LIMIT,
    )


def _sync_status(connection: sqlite3.Connection) -> DashboardSyncStatus:
    row = connection.execute(
        """
        SELECT MAX(finished_at) AS last_sync_time
        FROM sync_logs
        WHERE finished_at IS NOT NULL
        """
    ).fetchone()
    return DashboardSyncStatus(
        last_sync_time=row["last_sync_time"] if row is not None else None,
    )


def _validation_status(connection: sqlite3.Connection) -> DashboardValidationStatus:
    run = connection.execute(
        """
        SELECT id, status, error_count, warning_count, info_count, started_at
        FROM validation_runs
        ORDER BY started_at DESC, id DESC
        LIMIT 1
        """
    ).fetchone()
    if run is None:
        return DashboardValidationStatus(
            latest_status="not_started",
            error_count=0,
            warning_count=0,
            info_count=0,
            latest_run_at=None,
            recent_issues=[],
        )

    issue_rows = connection.execute(
        """
        SELECT
            severity,
            issue_type,
            message,
            excel_file,
            sheet_name,
            row_number,
            card_key,
            field_name,
            suggested_fix
        FROM validation_issues
        WHERE validation_run_id = ?
        ORDER BY
            CASE severity
              WHEN 'error' THEN 0
              WHEN 'warning' THEN 1
              ELSE 2
            END,
            excel_file,
            sheet_name,
            row_number,
            id
        LIMIT 8
        """,
        (run["id"],),
    ).fetchall()

    return DashboardValidationStatus(
        latest_status=run["status"],
        error_count=int(run["error_count"]),
        warning_count=int(run["warning_count"]),
        info_count=int(run["info_count"]),
        latest_run_at=run["started_at"],
        recent_issues=[
            DashboardValidationIssue(
                severity=row["severity"],
                issue_type=row["issue_type"],
                message=row["message"],
                excel_file=row["excel_file"],
                sheet_name=row["sheet_name"],
                row_number=row["row_number"],
                card_key=row["card_key"],
                field_name=row["field_name"],
                suggested_fix=row["suggested_fix"],
            )
            for row in issue_rows
        ],
    )


def _count(
    connection: sqlite3.Connection,
    sql: str,
    params: tuple = (),
) -> int:
    row = connection.execute(sql, params).fetchone()
    return int(row[0]) if row is not None else 0
