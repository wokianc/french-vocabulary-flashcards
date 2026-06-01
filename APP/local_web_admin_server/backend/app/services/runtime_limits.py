from __future__ import annotations

from backend.app.config import ServerSettings
from backend.app.schemas.dashboard import RuntimeLimitsInfo


def runtime_limits_from_settings(settings: ServerSettings) -> RuntimeLimitsInfo:
    return RuntimeLimitsInfo(
        max_upload_file_count=settings.max_upload_file_count,
        max_upload_file_bytes=settings.max_upload_file_bytes,
        max_zip_entries=settings.max_zip_entries,
        max_zip_uncompressed_bytes=settings.max_zip_uncompressed_bytes,
        max_zip_compression_ratio=settings.max_zip_compression_ratio,
        max_backup_restore_bytes=settings.max_backup_restore_bytes,
        rate_limit_window_seconds=settings.rate_limit_window_seconds,
        rate_limit_auth_per_window=settings.rate_limit_auth_per_window,
        rate_limit_admin_per_window=settings.rate_limit_admin_per_window,
        rate_limit_sync_per_window=settings.rate_limit_sync_per_window,
        rate_limit_max_buckets=settings.rate_limit_max_buckets,
    )
