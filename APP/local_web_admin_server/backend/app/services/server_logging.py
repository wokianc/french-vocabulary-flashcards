from __future__ import annotations

from collections import deque
from datetime import UTC, datetime
import logging
from logging.handlers import RotatingFileHandler
from pathlib import Path
import re

from backend.app.config import ServerSettings
from backend.app.schemas.dashboard import InstallerLogSummary, ServerLogEntry


SERVER_LOG_FILE_NAME = "server.log"
SERVER_LOG_FORMAT = "%(asctime)s %(levelname)s [%(name)s] %(message)s"
SERVER_LOG_DATE_FORMAT = "%Y-%m-%dT%H:%M:%S%z"
_HANDLER_MARKER = "_french_vocab_server_log_path"
_LOG_LINE_PATTERN = re.compile(
    r"^(?P<timestamp>\S+)\s+(?P<level>[A-Z]+)\s+\[(?P<source>[^\]]+)\]\s+(?P<message>.*)$",
    re.DOTALL,
)
_LOG_ENTRY_START_PATTERN = re.compile(
    r"(?=\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}[+-]\d{4}\s+[A-Z]+\s+\[)"
)
_REDACTIONS = (
    (re.compile(r"Bearer\s+[A-Za-z0-9._~+/=-]+", re.IGNORECASE), "Bearer [redacted]"),
    (
        re.compile(
            r"\b(cookie)([\"'=:\s]+)(.*?)(?=\s+(?:password|session_token|csrf_token|"
            r"access_token|refresh_token|token|authorization)\b|$)",
            re.IGNORECASE,
        ),
        r"\1\2[redacted]",
    ),
    (
        re.compile(
            r"\b(session_token|csrf_token|access_token|refresh_token|token|password|"
            r"authorization)([\"'=:\s]+)([^,\s\"'};]+)",
            re.IGNORECASE,
        ),
        r"\1\2[redacted]",
    ),
)


def server_log_path(settings: ServerSettings) -> Path:
    return settings.data_dir / "logs" / SERVER_LOG_FILE_NAME


def configure_server_logging(settings: ServerSettings) -> Path:
    path = server_log_path(settings)
    path.parent.mkdir(parents=True, exist_ok=True)

    root_logger = logging.getLogger()
    root_logger.setLevel(min(root_logger.level or logging.INFO, logging.INFO))
    resolved_path = str(path.resolve())

    for handler in list(root_logger.handlers):
        if getattr(handler, _HANDLER_MARKER, None) == resolved_path:
            return path
        if hasattr(handler, _HANDLER_MARKER):
            root_logger.removeHandler(handler)
            handler.close()

    file_handler = RotatingFileHandler(
        path,
        maxBytes=1_000_000,
        backupCount=3,
        encoding="utf-8",
    )
    setattr(file_handler, _HANDLER_MARKER, resolved_path)
    file_handler.setFormatter(logging.Formatter(SERVER_LOG_FORMAT, SERVER_LOG_DATE_FORMAT))
    file_handler.setLevel(logging.INFO)
    root_logger.addHandler(file_handler)
    return path


def read_recent_server_logs(settings: ServerSettings, *, limit: int = 80) -> list[ServerLogEntry]:
    path = server_log_path(settings)
    if not path.is_file():
        return []

    lines = _tail_lines(path, limit)
    return [_entry_from_line(line) for line in lines if line.strip()]


def list_installer_logs(
    settings: ServerSettings,
    *,
    limit: int = 12,
) -> list[InstallerLogSummary]:
    log_dir = settings.installer_log_dir
    if not log_dir.is_dir():
        return []

    log_files = sorted(
        log_dir.glob("install_env_*.log"),
        key=lambda path: path.stat().st_mtime,
        reverse=True,
    )
    return [
        InstallerLogSummary(
            file_name=path.name,
            path=str(path),
            size_bytes=path.stat().st_size,
            modified_at=datetime.fromtimestamp(path.stat().st_mtime, UTC).isoformat(),
        )
        for path in log_files[:limit]
        if path.is_file()
    ]


def _tail_lines(path: Path, limit: int) -> list[str]:
    text = path.read_text(encoding="utf-8", errors="replace")
    entries = [
        entry
        for entry in _LOG_ENTRY_START_PATTERN.split(text)
        if entry.strip()
    ]
    if entries:
        return list(deque(entries, maxlen=max(limit, 1)))
    return [line for line in text.splitlines()[-max(limit, 1) :]]


def _entry_from_line(line: str) -> ServerLogEntry:
    clean_line = _redact_sensitive_text(line.strip())
    match = _LOG_LINE_PATTERN.match(clean_line)
    if match is None:
        return ServerLogEntry(
            timestamp=None,
            level="INFO",
            source="server",
            message=clean_line,
        )

    return ServerLogEntry(
        timestamp=match.group("timestamp"),
        level=match.group("level"),
        source=match.group("source"),
        message=match.group("message"),
    )


def _redact_sensitive_text(value: str) -> str:
    redacted = value
    for pattern, replacement in _REDACTIONS:
        redacted = pattern.sub(replacement, redacted)
    return redacted
