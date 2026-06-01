from __future__ import annotations

from dataclasses import dataclass
from datetime import UTC, datetime
import json
from pathlib import Path, PurePosixPath
import shutil
import sqlite3
import tempfile
from uuid import uuid4
import zipfile

from backend.app.config import ServerSettings, ensure_runtime_directories
from backend.app.db import initialize_database


RESTORE_CONFIRMATION = "RESTORE LOCAL DATA"
BACKUP_PREFIX = "french_vocab_backup_"
BACKUP_SCHEMA_VERSION = 1
BACKUP_MANIFEST_NAME = "backup_manifest.json"
DATABASE_FILE_NAME = "server.sqlite"
DATABASE_SIDECAR_NAMES = ("server.sqlite-wal", "server.sqlite-shm")
RESTORABLE_ROOTS = (
    DATABASE_FILE_NAME,
    "import_plans",
    "libraries",
    "media",
    "bundles",
    "settings",
)
ARCHIVE_ALLOWED_TOP_LEVEL = set(RESTORABLE_ROOTS) | {BACKUP_MANIFEST_NAME}


@dataclass(frozen=True)
class BackupInfo:
    file_name: str
    file_path: str
    size_bytes: int
    created_at: str
    download_url: str


@dataclass(frozen=True)
class BackupStatus:
    data_dir: str
    database_path: str
    backup_dir: str
    restore_confirmation: str
    max_restore_upload_bytes: int
    restorable_roots: list[str]
    backups: list[BackupInfo]


@dataclass(frozen=True)
class BackupCreateResult:
    status: str
    backup: BackupInfo


@dataclass(frozen=True)
class BackupRestoreResult:
    status: str
    restored_paths: list[str]


class BackupServiceError(Exception):
    def __init__(self, status_code: int, detail: str):
        self.status_code = status_code
        self.detail = detail
        super().__init__(detail)


class BackupService:
    def __init__(self, settings: ServerSettings):
        self.settings = settings
        self.data_dir = settings.data_dir
        self.database_path = settings.database_path
        self.backup_dir = settings.data_dir / "backups"

    def status(self) -> BackupStatus:
        ensure_runtime_directories(self.settings)
        return BackupStatus(
            data_dir=str(self.data_dir),
            database_path=str(self.database_path),
            backup_dir=str(self.backup_dir),
            restore_confirmation=RESTORE_CONFIRMATION,
            max_restore_upload_bytes=self.settings.max_backup_restore_bytes,
            restorable_roots=list(RESTORABLE_ROOTS),
            backups=self.list_backups(),
        )

    def list_backups(self) -> list[BackupInfo]:
        ensure_runtime_directories(self.settings)
        backups = [
            self._backup_info(path)
            for path in self.backup_dir.glob(f"{BACKUP_PREFIX}*.zip")
            if path.is_file()
        ]
        return sorted(backups, key=lambda backup: backup.created_at, reverse=True)

    def create_backup(self) -> BackupCreateResult:
        ensure_runtime_directories(self.settings)
        if not self.database_path.is_file():
            raise BackupServiceError(
                409,
                "Database file is not available. Start the server once before creating a backup.",
            )

        backup_id = _timestamp_id()
        backup_path = self.backup_dir / f"{BACKUP_PREFIX}{backup_id}.zip"
        included_paths: list[str] = []

        with tempfile.TemporaryDirectory(
            dir=self.backup_dir,
            prefix=".backup_create_",
        ) as staging_dir_text:
            staging_dir = Path(staging_dir_text)
            database_copy = staging_dir / DATABASE_FILE_NAME
            staged_backup_path = staging_dir / backup_path.name
            _copy_sqlite_database(self.database_path, database_copy)

            with zipfile.ZipFile(
                staged_backup_path,
                mode="w",
                compression=zipfile.ZIP_DEFLATED,
                compresslevel=6,
            ) as archive:
                for archive_name, source_path in self._iter_backup_sources(database_copy):
                    _write_path_to_archive(archive, source_path, archive_name)
                    included_paths.append(archive_name)

                manifest = {
                    "schema_version": BACKUP_SCHEMA_VERSION,
                    "backup_id": backup_id,
                    "created_at": datetime.now(UTC).isoformat(),
                    "app_version": self.settings.version,
                    "data_dir": str(self.data_dir),
                    "included_paths": sorted(included_paths),
                    "settings_source": "server.sqlite/server_settings and settings/",
                }
                archive.writestr(
                    BACKUP_MANIFEST_NAME,
                    json.dumps(manifest, ensure_ascii=False, indent=2),
                )

            shutil.move(str(staged_backup_path), str(backup_path))

        return BackupCreateResult(status="created", backup=self._backup_info(backup_path))

    def backup_file_path(self, backup_name: str) -> Path:
        backup_path = (self.backup_dir / backup_name).resolve()
        if not _is_relative_to(backup_path, self.backup_dir.resolve()):
            raise BackupServiceError(400, "Invalid backup file name.")
        if not backup_path.name.startswith(BACKUP_PREFIX) or backup_path.suffix != ".zip":
            raise BackupServiceError(400, "Invalid backup file name.")
        if not backup_path.is_file():
            raise BackupServiceError(404, "Backup file not found.")
        return backup_path

    def restore_backup(
        self,
        backup_bytes: bytes,
        *,
        confirmation: str,
    ) -> BackupRestoreResult:
        ensure_runtime_directories(self.settings)
        self._validate_restore_request(
            confirmation=confirmation,
            backup_size_bytes=len(backup_bytes),
        )
        with tempfile.NamedTemporaryFile(
            delete=False,
            dir=self.backup_dir,
            prefix=".restore_upload_",
            suffix=".zip",
        ) as backup_file:
            backup_file.write(backup_bytes)
            backup_path = Path(backup_file.name)
        try:
            return self._restore_backup_path(backup_path)
        finally:
            backup_path.unlink(missing_ok=True)

    def restore_backup_file(
        self,
        backup_path: Path,
        *,
        confirmation: str,
    ) -> BackupRestoreResult:
        ensure_runtime_directories(self.settings)
        if not backup_path.is_file():
            raise BackupServiceError(400, "Backup ZIP file is not available.")
        self._validate_restore_request(
            confirmation=confirmation,
            backup_size_bytes=backup_path.stat().st_size,
        )
        return self._restore_backup_path(backup_path)

    def _validate_restore_request(
        self,
        *,
        confirmation: str,
        backup_size_bytes: int,
    ) -> None:
        if confirmation != RESTORE_CONFIRMATION:
            raise BackupServiceError(400, "Restore confirmation does not match.")
        if backup_size_bytes <= 0:
            raise BackupServiceError(400, "Backup ZIP file is empty.")
        if backup_size_bytes > self.settings.max_backup_restore_bytes:
            raise BackupServiceError(
                413,
                "Backup ZIP exceeds configured restore upload limit: "
                f"maximum is {self.settings.max_backup_restore_bytes} bytes.",
            )

    def _restore_backup_path(self, backup_path: Path) -> BackupRestoreResult:
        restored_roots: list[str]
        rollback_dir: Path | None = None

        with tempfile.TemporaryDirectory(
            dir=self.backup_dir,
            prefix=".restore_staging_",
        ) as staging_dir_text:
            staging_dir = Path(staging_dir_text)
            restored_roots = self._extract_and_validate_backup_file(
                backup_path,
                staging_dir,
            )
            rollback_dir = self.backup_dir / f".restore_rollback_{uuid4().hex}"
            rollback_dir.mkdir(parents=True, exist_ok=False)

            try:
                self._apply_restore(staging_dir, rollback_dir)
            except Exception as exc:
                self._rollback_restore(rollback_dir)
                raise BackupServiceError(500, "Backup restore failed and was rolled back.") from exc
            finally:
                if rollback_dir.exists():
                    shutil.rmtree(rollback_dir, ignore_errors=True)

        ensure_runtime_directories(self.settings)
        initialize_database(self.settings)
        return BackupRestoreResult(status="restored", restored_paths=restored_roots)

    def _iter_backup_sources(self, database_copy: Path):
        yield DATABASE_FILE_NAME, database_copy
        for root_name in RESTORABLE_ROOTS:
            if root_name == DATABASE_FILE_NAME:
                continue
            source_path = self.data_dir / root_name
            if source_path.exists():
                yield root_name, source_path

    def _extract_and_validate_backup_file(
        self,
        backup_path: Path,
        staging_dir: Path,
    ) -> list[str]:
        try:
            with zipfile.ZipFile(backup_path) as archive:
                entries = archive.infolist()
                self._validate_restore_archive_limits(entries)
                safe_entries = [_safe_archive_entry(entry) for entry in entries]
                names = {name for name, _entry in safe_entries}
                if BACKUP_MANIFEST_NAME not in names:
                    raise BackupServiceError(400, "Backup archive is missing backup_manifest.json.")
                if DATABASE_FILE_NAME not in names:
                    raise BackupServiceError(400, "Backup archive is missing server.sqlite.")
                _validate_backup_manifest(archive)

                for archive_name, entry in safe_entries:
                    if entry.is_dir():
                        (staging_dir / archive_name).mkdir(parents=True, exist_ok=True)
                        continue

                    target_path = (staging_dir / archive_name).resolve()
                    if not _is_relative_to(target_path, staging_dir.resolve()):
                        raise BackupServiceError(400, f"Unsafe backup entry: {entry.filename}")
                    target_path.parent.mkdir(parents=True, exist_ok=True)
                    with archive.open(entry) as source, target_path.open("wb") as target:
                        shutil.copyfileobj(source, target)
        except zipfile.BadZipFile as exc:
            raise BackupServiceError(400, "Backup file is not a valid ZIP archive.") from exc

        _validate_sqlite_database(staging_dir / DATABASE_FILE_NAME)
        return _restored_roots_from_staging(staging_dir)

    def _validate_restore_archive_limits(self, entries: list[zipfile.ZipInfo]) -> None:
        max_entries = int(self.settings.max_zip_entries)
        if len(entries) > max_entries:
            raise BackupServiceError(
                400,
                "Backup archive contains too many entries: "
                f"{len(entries)} received, maximum is {max_entries}.",
            )

        max_uncompressed_bytes = int(self.settings.max_zip_uncompressed_bytes)
        max_compression_ratio = int(self.settings.max_zip_compression_ratio)
        total_uncompressed_bytes = 0
        for entry in entries:
            if entry.is_dir():
                continue
            total_uncompressed_bytes += max(entry.file_size, 0)
            compressed_bytes = max(entry.compress_size, 1)
            if entry.file_size > 0 and entry.file_size / compressed_bytes > max_compression_ratio:
                raise BackupServiceError(
                    400,
                    "Backup archive entry compression ratio is too high: "
                    f"{entry.filename}.",
                )
            if total_uncompressed_bytes > max_uncompressed_bytes:
                raise BackupServiceError(
                    400,
                    "Backup archive is too large after decompression: "
                    f"maximum is {max_uncompressed_bytes} bytes.",
                )

    def _apply_restore(self, staging_dir: Path, rollback_dir: Path) -> None:
        for root_name in RESTORABLE_ROOTS:
            current_path = self.data_dir / root_name
            staging_path = staging_dir / root_name
            rollback_path = rollback_dir / root_name

            if root_name == DATABASE_FILE_NAME:
                for sidecar_name in DATABASE_SIDECAR_NAMES:
                    _move_if_exists(self.data_dir / sidecar_name, rollback_dir / sidecar_name)

            _move_if_exists(current_path, rollback_path)
            if staging_path.exists():
                _copy_path(staging_path, current_path)

    def _rollback_restore(self, rollback_dir: Path) -> None:
        for root_name in RESTORABLE_ROOTS:
            _remove_if_exists(self.data_dir / root_name)
        for sidecar_name in DATABASE_SIDECAR_NAMES:
            _remove_if_exists(self.data_dir / sidecar_name)

        for rollback_item in rollback_dir.iterdir():
            _move_if_exists(rollback_item, self.data_dir / rollback_item.name)

    def _backup_info(self, path: Path) -> BackupInfo:
        stat = path.stat()
        return BackupInfo(
            file_name=path.name,
            file_path=str(path),
            size_bytes=stat.st_size,
            created_at=datetime.fromtimestamp(stat.st_mtime, UTC).isoformat(),
            download_url=f"{self.settings.api_base_path}/backups/{path.name}",
        )


def _timestamp_id() -> str:
    stamp = datetime.now(UTC).strftime("%Y%m%d_%H%M%S")
    return f"{stamp}_{uuid4().hex[:8]}"


def _copy_sqlite_database(source_path: Path, target_path: Path) -> None:
    target_path.parent.mkdir(parents=True, exist_ok=True)
    source = sqlite3.connect(source_path)
    target = sqlite3.connect(target_path)
    try:
        source.backup(target)
    finally:
        target.close()
        source.close()


def _write_path_to_archive(
    archive: zipfile.ZipFile,
    source_path: Path,
    archive_name: str,
) -> None:
    if source_path.is_symlink():
        return

    if source_path.is_file():
        archive.write(source_path, archive_name)
        return

    if source_path.is_dir():
        archive.writestr(f"{archive_name.rstrip('/')}/", b"")
        for child in sorted(source_path.rglob("*")):
            if child.is_symlink():
                continue
            relative_name = child.relative_to(source_path).as_posix()
            if child.is_dir():
                archive.writestr(f"{archive_name}/{relative_name}/", b"")
                continue
            if child.is_file():
                archive.write(child, f"{archive_name}/{relative_name}")


def _safe_archive_entry(entry: zipfile.ZipInfo) -> tuple[str, zipfile.ZipInfo]:
    if entry.flag_bits & 0x1:
        raise BackupServiceError(400, f"Encrypted backup entries are not supported: {entry.filename}")

    archive_name = entry.filename.replace("\\", "/")
    if archive_name.startswith("/") or _looks_like_windows_absolute_path(archive_name):
        raise BackupServiceError(400, f"Unsafe backup entry: {entry.filename}")

    path = PurePosixPath(archive_name)
    parts = path.parts
    if not parts or any(part in {"", ".", ".."} for part in parts):
        raise BackupServiceError(400, f"Unsafe backup entry: {entry.filename}")
    if parts[0] not in ARCHIVE_ALLOWED_TOP_LEVEL:
        raise BackupServiceError(400, f"Unexpected backup entry: {entry.filename}")
    if parts[0] in {DATABASE_FILE_NAME, BACKUP_MANIFEST_NAME} and (
        len(parts) != 1 or entry.is_dir()
    ):
        raise BackupServiceError(400, f"Unsafe backup entry: {entry.filename}")

    return path.as_posix(), entry


def _looks_like_windows_absolute_path(path: str) -> bool:
    return len(path) >= 3 and path[1] == ":" and path[2] == "/"


def _validate_sqlite_database(database_path: Path) -> None:
    try:
        connection = sqlite3.connect(database_path)
        try:
            result = connection.execute("PRAGMA integrity_check").fetchone()
        finally:
            connection.close()
    except sqlite3.DatabaseError as exc:
        raise BackupServiceError(400, "Backup server.sqlite is not a valid SQLite database.") from exc

    if result is None or result[0] != "ok":
        raise BackupServiceError(400, "Backup server.sqlite failed integrity check.")


def _validate_backup_manifest(archive: zipfile.ZipFile) -> None:
    try:
        payload = json.loads(archive.read(BACKUP_MANIFEST_NAME).decode("utf-8"))
    except (KeyError, UnicodeDecodeError, json.JSONDecodeError, zipfile.BadZipFile) as exc:
        raise BackupServiceError(400, "Backup manifest is not valid JSON.") from exc

    if not isinstance(payload, dict):
        raise BackupServiceError(400, "Backup manifest must be a JSON object.")

    schema_version = payload.get("schema_version")
    if schema_version != BACKUP_SCHEMA_VERSION:
        raise BackupServiceError(400, "Backup manifest schema version is not supported.")


def _restored_roots_from_staging(staging_dir: Path) -> list[str]:
    restored = [
        root_name
        for root_name in RESTORABLE_ROOTS
        if (staging_dir / root_name).exists()
    ]
    return restored


def _copy_path(source: Path, destination: Path) -> None:
    destination.parent.mkdir(parents=True, exist_ok=True)
    if source.is_dir():
        shutil.copytree(source, destination, dirs_exist_ok=True)
    else:
        shutil.copy2(source, destination)


def _move_if_exists(source: Path, destination: Path) -> None:
    if not source.exists():
        return
    destination.parent.mkdir(parents=True, exist_ok=True)
    if destination.exists():
        _remove_if_exists(destination)
    shutil.move(str(source), str(destination))


def _remove_if_exists(path: Path) -> None:
    if path.is_dir():
        shutil.rmtree(path)
    elif path.exists():
        path.unlink()


def _is_relative_to(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
    except ValueError:
        return False
    return True
