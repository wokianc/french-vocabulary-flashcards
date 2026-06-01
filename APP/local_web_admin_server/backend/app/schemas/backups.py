from __future__ import annotations

from pydantic import BaseModel


class BackupInfoResponse(BaseModel):
    file_name: str
    file_path: str
    size_bytes: int
    created_at: str
    download_url: str


class BackupStatusResponse(BaseModel):
    data_dir: str
    database_path: str
    backup_dir: str
    restore_confirmation: str
    max_restore_upload_bytes: int
    restorable_roots: list[str]
    backups: list[BackupInfoResponse]


class BackupCreateResponse(BaseModel):
    status: str
    backup: BackupInfoResponse


class BackupRestoreResponse(BaseModel):
    status: str
    restored_paths: list[str]
