from __future__ import annotations

import hashlib
import sqlite3
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable

from backend.app.config import ServerSettings
from backend.app.db.connection import open_connection


SQL_MIGRATIONS_DIR = Path(__file__).resolve().parent / "sql_migrations"
AUTH_MIGRATION_NAME = "w04_auth_users_sessions_devices"
BASELINE_MIGRATION_NAME = "0001_initial_schema"
BASELINE_REQUIRED_COLUMNS = {
    "libraries": {"id", "name", "active_version_id", "created_at", "updated_at"},
    "source_excel_files": {
        "id",
        "library_id",
        "file_name",
        "original_path",
        "sha256",
        "size_bytes",
        "imported_at",
        "created_at",
    },
    "source_sheets": {
        "id",
        "source_excel_file_id",
        "sheet_name",
        "row_count",
        "parsed_at",
        "created_at",
    },
    "mobile_groups": {"id", "library_id", "name", "sort_order", "created_at", "updated_at"},
    "mobile_group_sources": {
        "id",
        "mobile_group_id",
        "source_sheet_id",
        "sort_order",
        "created_at",
    },
    "cards": {
        "id",
        "library_id",
        "card_key",
        "word_type",
        "french_word",
        "zh_translation",
        "en_translation",
        "concept_explanation",
        "initial_familiarity",
        "source_excel_file",
        "source_sheet_name",
        "source_row_number",
        "is_archived",
        "created_at",
        "updated_at",
    },
    "noun_details": {
        "card_key",
        "gender",
        "masc_singular",
        "masc_plural",
        "fem_singular",
        "fem_plural",
    },
    "examples": {
        "id",
        "card_key",
        "example_index",
        "fr_text",
        "zh_text",
        "en_text",
        "created_at",
        "updated_at",
    },
    "media_assets": {
        "id",
        "card_key",
        "asset_type",
        "asset_role",
        "asset_index",
        "original_filename",
        "relative_path",
        "sha256",
        "mime_type",
        "size_bytes",
        "is_missing",
        "created_at",
    },
    "card_group_memberships": {
        "id",
        "mobile_group_id",
        "card_key",
        "source_sheet_id",
        "source_row_number",
        "sort_order",
        "created_at",
    },
    "library_versions": {
        "id",
        "library_id",
        "version",
        "manifest_json",
        "bundle_path",
        "bundle_sha256",
        "group_count",
        "card_count",
        "asset_count",
        "created_at",
    },
    "import_plans": {"id", "plan_name", "plan_json", "created_at", "updated_at"},
    "validation_runs": {
        "id",
        "import_plan_id",
        "status",
        "error_count",
        "warning_count",
        "info_count",
        "started_at",
        "finished_at",
    },
    "validation_issues": {
        "id",
        "validation_run_id",
        "severity",
        "issue_type",
        "message",
        "excel_file",
        "sheet_name",
        "row_number",
        "card_key",
        "field_name",
        "suggested_fix",
        "group_id",
        "group_name",
        "created_at",
    },
    "users": {"id", "username", "display_name", "created_at", "updated_at", "is_active"},
    "user_passwords": {
        "user_id",
        "password_hash",
        "password_salt",
        "password_algorithm",
        "created_at",
        "updated_at",
    },
    "devices": {
        "id",
        "user_id",
        "device_id",
        "device_name",
        "platform",
        "is_active",
        "last_seen_at",
        "created_at",
        "updated_at",
    },
    "user_sessions": {
        "id",
        "user_id",
        "device_record_id",
        "session_token_hash",
        "created_at",
        "updated_at",
        "expires_at",
        "revoked_at",
        "last_seen_at",
    },
    "user_card_states": {
        "id",
        "user_id",
        "card_key",
        "familiarity",
        "mastered",
        "deleted",
        "last_studied_at",
        "created_at",
        "updated_at",
    },
    "user_group_removals": {
        "id",
        "user_id",
        "mobile_group_id",
        "card_key",
        "removed_at",
        "updated_at",
    },
    "user_element_visibility_states": {
        "id",
        "user_id",
        "card_key",
        "element_key",
        "is_visible",
        "created_at",
        "updated_at",
    },
    "user_image_states": {
        "id",
        "user_id",
        "card_key",
        "active_image_index",
        "is_hidden",
        "created_at",
        "updated_at",
    },
    "user_text_overrides": {
        "id",
        "user_id",
        "card_key",
        "field_key",
        "override_text",
        "created_at",
        "updated_at",
    },
    "sync_events": {
        "id",
        "user_id",
        "device_record_id",
        "entity_type",
        "entity_key",
        "operation",
        "payload_json",
        "updated_at",
        "created_at",
    },
    "sync_logs": {
        "id",
        "user_id",
        "device_record_id",
        "direction",
        "status",
        "accepted_count",
        "rejected_count",
        "error_message",
        "started_at",
        "finished_at",
    },
    "server_settings": {"key", "value", "value_type", "updated_at"},
}


class MigrationError(RuntimeError):
    """Raised when a schema migration cannot be applied safely."""


@dataclass(frozen=True)
class AppliedMigration:
    name: str
    version: str
    checksum: str


@dataclass(frozen=True)
class DatabaseInfo:
    database_path: Path
    applied_migrations: tuple[AppliedMigration, ...]


def initialize_database(settings_or_path: ServerSettings | Path | str) -> DatabaseInfo:
    database_path = _resolve_database_path(settings_or_path)
    connection = open_connection(database_path)
    try:
        applied_migrations = apply_migrations(connection)
    finally:
        connection.close()

    return DatabaseInfo(
        database_path=database_path,
        applied_migrations=tuple(applied_migrations),
    )


def apply_migrations(
    connection: sqlite3.Connection,
    migrations_dir: Path = SQL_MIGRATIONS_DIR,
) -> list[AppliedMigration]:
    _ensure_schema_migrations_table(connection)
    _ensure_legacy_table_compatibility(connection)
    applied = _load_applied_migrations(connection)
    applied_now: list[AppliedMigration] = []

    for migration_path in _iter_migration_files(migrations_dir):
        migration = _read_migration(migration_path)
        existing_checksum = applied.get(migration.name)

        if migration.name in applied:
            if not existing_checksum:
                if _accept_rebased_baseline_migration(connection, migration):
                    applied[migration.name] = migration.checksum
                    continue
                raise MigrationError(
                    "Applied migration is missing checksum: "
                    f"{migration.version} {migration.name}"
                )
            if existing_checksum != migration.checksum:
                if _accept_rebased_baseline_migration(connection, migration):
                    applied[migration.name] = migration.checksum
                    continue
                raise MigrationError(
                    "Applied migration checksum changed: "
                    f"{migration.version} {migration.name}"
                )
            continue

        try:
            _run_migration_script(connection, migration_path.read_text(encoding="utf-8"))
        except sqlite3.Error as exc:
            connection.rollback()
            raise MigrationError(
                f"Failed to apply migration: {migration_path.name}"
            ) from exc
        connection.execute(
            """
            INSERT INTO schema_migrations (name, version, checksum, applied_at)
            VALUES (?, ?, ?, CURRENT_TIMESTAMP)
            """,
            (migration.name, migration.version, migration.checksum),
        )
        connection.commit()
        applied[migration.name] = migration.checksum
        applied_now.append(migration)

    return applied_now


def apply_auth_migrations(database_path: Path) -> None:
    """Backward-compatible entry point for the W04 auth repository.

    W03 owns the full initial schema now, including auth/session tables.
    """

    initialize_database(database_path)


def _resolve_database_path(settings_or_path: ServerSettings | Path | str) -> Path:
    if isinstance(settings_or_path, ServerSettings):
        return settings_or_path.database_path
    return Path(settings_or_path)


def _ensure_schema_migrations_table(connection: sqlite3.Connection) -> None:
    connection.execute(
        """
        CREATE TABLE IF NOT EXISTS schema_migrations (
            name TEXT PRIMARY KEY,
            version TEXT,
            checksum TEXT,
            applied_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
        )
        """
    )

    existing_columns = {
        row["name"]
        for row in connection.execute("PRAGMA table_info(schema_migrations)").fetchall()
    }
    if "version" not in existing_columns:
        connection.execute("ALTER TABLE schema_migrations ADD COLUMN version TEXT")
    if "checksum" not in existing_columns:
        connection.execute("ALTER TABLE schema_migrations ADD COLUMN checksum TEXT")
    connection.commit()


def _ensure_legacy_table_compatibility(connection: sqlite3.Connection) -> None:
    if not _table_exists(connection, "server_settings"):
        return

    server_settings_columns = _table_columns(connection, "server_settings")
    if "value_type" not in server_settings_columns:
        connection.execute(
            "ALTER TABLE server_settings ADD COLUMN value_type TEXT NOT NULL DEFAULT 'string'"
        )
    if _table_exists(connection, "user_card_states"):
        user_card_state_columns = _table_columns(connection, "user_card_states")
        if "last_studied_at" not in user_card_state_columns:
            connection.execute(
                "ALTER TABLE user_card_states ADD COLUMN last_studied_at TEXT"
            )
    if _table_exists(connection, "validation_issues"):
        validation_issue_columns = _table_columns(connection, "validation_issues")
        if "group_id" not in validation_issue_columns:
            connection.execute("ALTER TABLE validation_issues ADD COLUMN group_id TEXT")
        if "group_name" not in validation_issue_columns:
            connection.execute("ALTER TABLE validation_issues ADD COLUMN group_name TEXT")
    connection.commit()


def _load_applied_migrations(connection: sqlite3.Connection) -> dict[str, str | None]:
    rows = connection.execute(
        "SELECT name, checksum FROM schema_migrations"
    ).fetchall()
    return {row["name"]: row["checksum"] for row in rows}


def _table_exists(connection: sqlite3.Connection, table_name: str) -> bool:
    row = connection.execute(
        """
        SELECT 1
        FROM sqlite_master
        WHERE type = 'table' AND name = ?
        """,
        (table_name,),
    ).fetchone()
    return row is not None


def _table_columns(connection: sqlite3.Connection, table_name: str) -> set[str]:
    return {
        row["name"]
        for row in connection.execute(f"PRAGMA table_info({table_name})").fetchall()
    }


def _accept_rebased_baseline_migration(
    connection: sqlite3.Connection,
    migration: AppliedMigration,
) -> bool:
    """Accept pre-commit baseline checksum drift only for a matching schema.

    Early local builds briefly created W03 and W04 schema in separate migrations.
    The current baseline folds them into 0001. Existing local databases with the
    same table shape should keep starting, while incomplete or corrupted schemas
    must still fail loudly.
    """

    if migration.name != BASELINE_MIGRATION_NAME:
        return False
    if not _database_matches_baseline_schema(connection):
        return False

    connection.execute(
        """
        UPDATE schema_migrations
        SET version = ?, checksum = ?
        WHERE name = ?
        """,
        (migration.version, migration.checksum, migration.name),
    )
    connection.commit()
    return True


def _database_matches_baseline_schema(connection: sqlite3.Connection) -> bool:
    for table_name, required_columns in BASELINE_REQUIRED_COLUMNS.items():
        if not _table_exists(connection, table_name):
            return False
        if not required_columns.issubset(_table_columns(connection, table_name)):
            return False
    return True


def _iter_migration_files(migrations_dir: Path) -> Iterable[Path]:
    if not migrations_dir.exists():
        raise MigrationError(f"Migration directory does not exist: {migrations_dir}")
    return sorted(migrations_dir.glob("*.sql"))


def _run_migration_script(connection: sqlite3.Connection, script: str) -> None:
    connection.executescript(f"BEGIN;\n{script}\nCOMMIT;")


def _read_migration(migration_path: Path) -> AppliedMigration:
    parts = migration_path.stem.split("_", 1)
    if len(parts) != 2 or not parts[0].isdigit():
        raise MigrationError(f"Invalid migration filename: {migration_path.name}")

    content = migration_path.read_bytes()
    return AppliedMigration(
        name=migration_path.stem,
        version=parts[0],
        checksum=hashlib.sha256(content).hexdigest(),
    )
