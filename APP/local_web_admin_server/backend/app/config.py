from __future__ import annotations

import os
from dataclasses import dataclass
from functools import lru_cache
from ipaddress import ip_address
from pathlib import Path
from urllib.parse import urlparse

from .services.storage_paths import LocalStoragePaths, RuntimeDirectory


APP_NAME = "French Vocabulary Local Server"
APP_VERSION = "0.1.0-w21"
API_BASE_PATH = "/api"
MDNS_SERVICE_TYPE = "_french_vocab_server._tcp.local."
MDNS_SERVICE_INSTANCE = "French Vocabulary Local Server"
DEFAULT_CORS_ALLOWED_ORIGINS = (
    "http://localhost:5173",
    "http://127.0.0.1:5173",
    "http://localhost:4173",
    "http://127.0.0.1:4173",
)
RUNTIME_SUBDIRECTORIES = tuple(directory.value for directory in RuntimeDirectory)
DEFAULT_MAX_UPLOAD_FILE_COUNT = 50
DEFAULT_MAX_UPLOAD_FILE_BYTES = 200 * 1024 * 1024
DEFAULT_MAX_ZIP_ENTRIES = 5_000
DEFAULT_MAX_ZIP_UNCOMPRESSED_BYTES = 1024 * 1024 * 1024
DEFAULT_MAX_ZIP_COMPRESSION_RATIO = 200
DEFAULT_MAX_BACKUP_RESTORE_BYTES = 1024 * 1024 * 1024
DEFAULT_RATE_LIMIT_WINDOW_SECONDS = 60
DEFAULT_RATE_LIMIT_AUTH_PER_WINDOW = 120
DEFAULT_RATE_LIMIT_ADMIN_PER_WINDOW = 240
DEFAULT_RATE_LIMIT_SYNC_PER_WINDOW = 600
DEFAULT_RATE_LIMIT_MAX_BUCKETS = 10_000


@dataclass(frozen=True)
class ServerSettings:
    app_name: str
    version: str
    host: str
    port: int
    data_dir: Path
    database_path: Path
    frontend_dist_dir: Path
    installer_log_dir: Path
    api_base_path: str
    mdns_enabled: bool
    mdns_service_type: str
    mdns_service_instance: str
    cors_allowed_origins: tuple[str, ...]
    cors_rejected_origins: tuple[str, ...]
    max_upload_file_count: int = DEFAULT_MAX_UPLOAD_FILE_COUNT
    max_upload_file_bytes: int = DEFAULT_MAX_UPLOAD_FILE_BYTES
    max_zip_entries: int = DEFAULT_MAX_ZIP_ENTRIES
    max_zip_uncompressed_bytes: int = DEFAULT_MAX_ZIP_UNCOMPRESSED_BYTES
    max_zip_compression_ratio: int = DEFAULT_MAX_ZIP_COMPRESSION_RATIO
    max_backup_restore_bytes: int = DEFAULT_MAX_BACKUP_RESTORE_BYTES
    rate_limit_window_seconds: int = DEFAULT_RATE_LIMIT_WINDOW_SECONDS
    rate_limit_auth_per_window: int = DEFAULT_RATE_LIMIT_AUTH_PER_WINDOW
    rate_limit_admin_per_window: int = DEFAULT_RATE_LIMIT_ADMIN_PER_WINDOW
    rate_limit_sync_per_window: int = DEFAULT_RATE_LIMIT_SYNC_PER_WINDOW
    rate_limit_max_buckets: int = DEFAULT_RATE_LIMIT_MAX_BUCKETS

    @property
    def local_url(self) -> str:
        return f"http://localhost:{self.port}"

    @property
    def bind_warning(self) -> str | None:
        if self.host in {"0.0.0.0", "::"}:
            return (
                "Server is listening on all interfaces for same-LAN mobile access. "
                "Do not expose this port to the public internet."
            )
        return None

    @property
    def security_warnings(self) -> tuple[str, ...]:
        warnings: list[str] = []
        if self.bind_warning:
            warnings.append(self.bind_warning)
        if self.cors_rejected_origins:
            rejected = ", ".join(self.cors_rejected_origins)
            warnings.append(
                "Ignored non-local or unrestricted CORS origins: "
                f"{rejected}."
            )
        return tuple(warnings)


def _default_data_dir() -> Path:
    local_app_data = os.environ.get("LOCALAPPDATA")
    if local_app_data:
        return Path(local_app_data) / "FrenchVocabLocalServer"
    return Path.home() / ".french_vocab_local_server"


def _project_root() -> Path:
    return Path(__file__).resolve().parents[2]


def _env_bool(name: str, default: bool) -> bool:
    value = os.environ.get(name)
    if value is None:
        return default
    return value.strip().lower() in {"1", "true", "yes", "on"}


def _env_int(name: str, default: int, *, minimum: int = 1) -> int:
    value = os.environ.get(name)
    if value is None:
        return default
    try:
        parsed = int(value.strip())
    except ValueError:
        return default
    return max(parsed, minimum)


def _env_csv(name: str, default: tuple[str, ...]) -> tuple[str, ...]:
    value = os.environ.get(name)
    if value is None:
        return default
    return tuple(item.strip() for item in value.split(",") if item.strip())


def _normalize_cors_origins(
    raw_origins: tuple[str, ...],
) -> tuple[tuple[str, ...], tuple[str, ...]]:
    allowed: list[str] = []
    rejected: list[str] = []

    for raw_origin in raw_origins:
        origin = raw_origin.rstrip("/")
        if origin == "*" or not _is_local_network_origin(origin):
            rejected.append(raw_origin)
            continue
        if origin not in allowed:
            allowed.append(origin)

    return tuple(allowed), tuple(rejected)


def _is_local_network_origin(origin: str) -> bool:
    parsed = urlparse(origin)
    if parsed.scheme not in {"http", "https"} or not parsed.hostname:
        return False

    hostname = parsed.hostname.lower()
    if hostname == "localhost" or hostname.endswith(".local"):
        return True

    try:
        address = ip_address(hostname)
    except ValueError:
        return False

    return address.is_loopback or address.is_private or address.is_link_local


@lru_cache(maxsize=1)
def get_settings() -> ServerSettings:
    data_dir = Path(
        os.environ.get("FRENCH_VOCAB_SERVER_DATA_DIR", _default_data_dir())
    ).expanduser()
    host = os.environ.get("FRENCH_VOCAB_SERVER_HOST", "0.0.0.0")
    port = int(os.environ.get("FRENCH_VOCAB_SERVER_PORT", "8765"))
    mdns_enabled = _env_bool("FRENCH_VOCAB_SERVER_MDNS_ENABLED", True)
    project_root = _project_root()
    installer_log_dir = Path(
        os.environ.get("FRENCH_VOCAB_INSTALLER_LOG_DIR", project_root / "logs")
    ).expanduser()
    frontend_dist_dir = Path(
        os.environ.get(
            "FRENCH_VOCAB_FRONTEND_DIST_DIR",
            project_root / "frontend" / "dist",
        )
    ).expanduser()
    cors_allowed_origins, cors_rejected_origins = _normalize_cors_origins(
        _env_csv("FRENCH_VOCAB_CORS_ORIGINS", DEFAULT_CORS_ALLOWED_ORIGINS)
    )

    return ServerSettings(
        app_name=APP_NAME,
        version=APP_VERSION,
        host=host,
        port=port,
        data_dir=data_dir,
        database_path=data_dir / "server.sqlite",
        frontend_dist_dir=frontend_dist_dir,
        installer_log_dir=installer_log_dir,
        api_base_path=API_BASE_PATH,
        mdns_enabled=mdns_enabled,
        mdns_service_type=MDNS_SERVICE_TYPE,
        mdns_service_instance=os.environ.get(
            "FRENCH_VOCAB_SERVER_MDNS_NAME", MDNS_SERVICE_INSTANCE
        ),
        cors_allowed_origins=cors_allowed_origins,
        cors_rejected_origins=cors_rejected_origins,
        max_upload_file_count=_env_int(
            "FRENCH_VOCAB_MAX_UPLOAD_FILE_COUNT",
            DEFAULT_MAX_UPLOAD_FILE_COUNT,
        ),
        max_upload_file_bytes=_env_int(
            "FRENCH_VOCAB_MAX_UPLOAD_FILE_BYTES",
            DEFAULT_MAX_UPLOAD_FILE_BYTES,
        ),
        max_zip_entries=_env_int(
            "FRENCH_VOCAB_MAX_ZIP_ENTRIES",
            DEFAULT_MAX_ZIP_ENTRIES,
        ),
        max_zip_uncompressed_bytes=_env_int(
            "FRENCH_VOCAB_MAX_ZIP_UNCOMPRESSED_BYTES",
            DEFAULT_MAX_ZIP_UNCOMPRESSED_BYTES,
        ),
        max_zip_compression_ratio=_env_int(
            "FRENCH_VOCAB_MAX_ZIP_COMPRESSION_RATIO",
            DEFAULT_MAX_ZIP_COMPRESSION_RATIO,
        ),
        max_backup_restore_bytes=_env_int(
            "FRENCH_VOCAB_MAX_BACKUP_RESTORE_BYTES",
            DEFAULT_MAX_BACKUP_RESTORE_BYTES,
        ),
        rate_limit_window_seconds=_env_int(
            "FRENCH_VOCAB_RATE_LIMIT_WINDOW_SECONDS",
            DEFAULT_RATE_LIMIT_WINDOW_SECONDS,
        ),
        rate_limit_auth_per_window=_env_int(
            "FRENCH_VOCAB_RATE_LIMIT_AUTH_PER_WINDOW",
            DEFAULT_RATE_LIMIT_AUTH_PER_WINDOW,
        ),
        rate_limit_admin_per_window=_env_int(
            "FRENCH_VOCAB_RATE_LIMIT_ADMIN_PER_WINDOW",
            DEFAULT_RATE_LIMIT_ADMIN_PER_WINDOW,
        ),
        rate_limit_sync_per_window=_env_int(
            "FRENCH_VOCAB_RATE_LIMIT_SYNC_PER_WINDOW",
            DEFAULT_RATE_LIMIT_SYNC_PER_WINDOW,
        ),
        rate_limit_max_buckets=_env_int(
            "FRENCH_VOCAB_RATE_LIMIT_MAX_BUCKETS",
            DEFAULT_RATE_LIMIT_MAX_BUCKETS,
        ),
    )


def ensure_runtime_directories(settings: ServerSettings) -> None:
    LocalStoragePaths(settings.data_dir).ensure_runtime_directories()
