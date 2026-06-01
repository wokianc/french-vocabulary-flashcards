from __future__ import annotations

import re
from dataclasses import dataclass
from enum import Enum
from pathlib import Path, PurePosixPath


class StoragePathError(ValueError):
    pass


class RuntimeDirectory(str, Enum):
    LIBRARIES = "libraries"
    IMPORT_PLANS = "import_plans"
    UPLOADS = "uploads"
    MEDIA = "media"
    BUNDLES = "bundles"
    SETTINGS = "settings"
    BACKUPS = "backups"
    LOGS = "logs"


SAFE_STORAGE_ID_PATTERN = re.compile(r"^[A-Za-z0-9][A-Za-z0-9_.\-]{0,159}$")


@dataclass(frozen=True)
class LocalStoragePaths:
    """Local runtime path resolver kept behind one interface for future storage backends."""

    data_dir: Path

    @property
    def root(self) -> Path:
        return self.data_dir.expanduser()

    @property
    def import_plans_dir(self) -> Path:
        return self.directory(RuntimeDirectory.IMPORT_PLANS)

    @property
    def bundles_dir(self) -> Path:
        return self.directory(RuntimeDirectory.BUNDLES)

    @property
    def media_dir(self) -> Path:
        return self.directory(RuntimeDirectory.MEDIA)

    def ensure_runtime_directories(self) -> None:
        self.root.mkdir(parents=True, exist_ok=True)
        for directory in RuntimeDirectory:
            self.directory(directory).mkdir(parents=True, exist_ok=True)

    def directory(self, directory: RuntimeDirectory | str) -> Path:
        directory_name = directory.value if isinstance(directory, RuntimeDirectory) else directory
        return self.root / directory_name

    def library_version_dir(self, library_id: str, version: str) -> Path:
        safe_library_id = _safe_storage_id(library_id, "library_id")
        safe_version = _safe_storage_id(version, "library_version")
        return self.directory(RuntimeDirectory.LIBRARIES) / safe_library_id / safe_version

    def bundle_relative_path(self, library_id: str, version: str) -> Path:
        safe_library_id = _safe_storage_id(library_id, "library_id")
        safe_version = _safe_storage_id(version, "library_version")
        return Path(RuntimeDirectory.BUNDLES.value) / f"{safe_library_id}_{safe_version}.zip"

    def media_type_dir(self, asset_type: str) -> Path:
        if asset_type == "image":
            return self.media_dir / "images"
        if asset_type == "audio":
            return self.media_dir / "audio"
        raise StoragePathError(f"Unknown media asset type: {asset_type}")

    def resolve_runtime_path(self, value: str | Path) -> Path:
        raw_path = Path(value)
        if raw_path.is_absolute():
            candidate = raw_path
        else:
            _reject_unsafe_relative_parts(str(value))
            candidate = self.root / raw_path

        resolved = candidate.resolve()
        root = self.root.resolve()
        if not _is_relative_to(resolved, root):
            raise StoragePathError("Path cannot escape the server data directory.")
        return resolved


def _safe_storage_id(value: str, field_name: str) -> str:
    normalized = value.strip()
    if not normalized:
        raise StoragePathError(f"{field_name} cannot be empty.")
    if not SAFE_STORAGE_ID_PATTERN.fullmatch(normalized):
        raise StoragePathError(
            f"{field_name} must use only letters, numbers, '.', '_' or '-'."
        )
    return normalized


def _reject_unsafe_relative_parts(value: str) -> None:
    normalized = value.replace("\\", "/").strip()
    if not normalized:
        raise StoragePathError("Path cannot be empty.")
    if PurePosixPath(normalized).is_absolute() or normalized.startswith("/"):
        raise StoragePathError("Relative runtime path cannot be absolute.")
    for part in PurePosixPath(normalized).parts:
        if part == "..":
            raise StoragePathError("Path cannot escape the server data directory.")
        if ":" in part:
            raise StoragePathError("Path cannot contain drive or stream separators.")


def _is_relative_to(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
    except ValueError:
        return False
    return True
