from __future__ import annotations

from pydantic import BaseModel, Field


class RuntimeLimitsInfo(BaseModel):
    max_upload_file_count: int
    max_upload_file_bytes: int
    max_zip_entries: int
    max_zip_uncompressed_bytes: int
    max_zip_compression_ratio: int
    max_backup_restore_bytes: int
    rate_limit_window_seconds: int
    rate_limit_auth_per_window: int
    rate_limit_admin_per_window: int
    rate_limit_sync_per_window: int
    rate_limit_max_buckets: int


class DashboardServerStatus(BaseModel):
    status: str
    server_name: str
    version: str
    local_url: str
    lan_url: str | None
    manual_connection_url: str
    mdns_status: str
    mdns_enabled: bool
    bind_warning: str | None
    runtime_limits: RuntimeLimitsInfo


class DashboardLibraryStatus(BaseModel):
    has_active_library: bool
    library_version: str
    last_build_time: str | None
    group_count: int
    card_count: int
    media_count: int
    bundle_status: str


class DashboardUserStatus(BaseModel):
    user_count: int
    active_device_count: int
    active_device_limit: int


class DashboardSyncStatus(BaseModel):
    last_sync_time: str | None


class DashboardValidationIssue(BaseModel):
    severity: str
    issue_type: str
    message: str
    excel_file: str | None
    sheet_name: str | None
    row_number: int | None
    card_key: str | None
    field_name: str | None
    suggested_fix: str | None


class DashboardValidationStatus(BaseModel):
    latest_status: str
    error_count: int
    warning_count: int
    info_count: int
    latest_run_at: str | None
    recent_issues: list[DashboardValidationIssue] = Field(default_factory=list)


class ServerDashboardResponse(BaseModel):
    server: DashboardServerStatus
    library: DashboardLibraryStatus
    users: DashboardUserStatus
    sync: DashboardSyncStatus
    validation: DashboardValidationStatus


class ServerLogEntry(BaseModel):
    timestamp: str | None
    level: str
    source: str
    message: str


class InstallerLogSummary(BaseModel):
    file_name: str
    path: str
    size_bytes: int
    modified_at: str


class ServerLogsResponse(BaseModel):
    server_log_path: str
    installer_log_directory: str
    entries: list[ServerLogEntry]
    installer_logs: list[InstallerLogSummary]
