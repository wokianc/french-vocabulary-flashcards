from __future__ import annotations

import sqlite3

import pytest

from backend.app.db import (
    MigrationError,
    apply_migrations,
    connect_database,
    initialize_database,
)
from backend.app.repositories import (
    CardRepository,
    LibraryRepository,
    SettingsRepository,
    UserRepository,
    UserStateRepository,
)


REQUIRED_TABLES = {
    "libraries",
    "source_excel_files",
    "source_sheets",
    "mobile_groups",
    "mobile_group_sources",
    "cards",
    "noun_details",
    "examples",
    "media_assets",
    "card_group_memberships",
    "library_versions",
    "import_plans",
    "validation_runs",
    "validation_issues",
    "users",
    "user_passwords",
    "user_sessions",
    "devices",
    "user_card_states",
    "user_group_removals",
    "user_element_visibility_states",
    "user_image_states",
    "user_text_overrides",
    "sync_events",
    "sync_logs",
    "server_settings",
}


def test_initialize_database_creates_required_w03_tables(tmp_path):
    database_path = tmp_path / "server.sqlite"

    info = initialize_database(database_path)

    assert info.database_path == database_path
    assert [migration.version for migration in info.applied_migrations] == [
        "0001",
        "0002",
        "0003",
    ]
    assert database_path.is_file()

    connection = connect_database(database_path)
    try:
        rows = connection.execute(
            "SELECT name FROM sqlite_master WHERE type = 'table'"
        ).fetchall()
        table_names = {row["name"] for row in rows}
        validation_issue_columns = {
            row["name"]
            for row in connection.execute(
                "PRAGMA table_info(validation_issues)"
            ).fetchall()
        }
    finally:
        connection.close()

    assert REQUIRED_TABLES.issubset(table_names)
    assert "schema_migrations" in table_names
    assert {"group_id", "group_name"}.issubset(validation_issue_columns)


def test_migrations_are_idempotent(tmp_path):
    database_path = tmp_path / "server.sqlite"
    initialize_database(database_path)

    second_run = initialize_database(database_path)

    assert second_run.applied_migrations == ()

    connection = connect_database(database_path)
    try:
        row = connection.execute(
            "SELECT COUNT(*) AS count FROM schema_migrations"
        ).fetchone()
    finally:
        connection.close()

    assert row["count"] == 3


def test_initialize_database_migrates_legacy_auth_schema_without_data_loss(tmp_path):
    database_path = tmp_path / "server.sqlite"
    connection = sqlite3.connect(database_path)
    try:
        connection.executescript(
            """
            CREATE TABLE schema_migrations (
                name TEXT PRIMARY KEY,
                applied_at TEXT NOT NULL
            );
            INSERT INTO schema_migrations (name, applied_at)
            VALUES ('w04_auth_users_sessions_devices', '2026-05-12T00:00:00Z');

            CREATE TABLE users (
                id TEXT PRIMARY KEY,
                username TEXT NOT NULL UNIQUE COLLATE NOCASE,
                display_name TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
            );
            INSERT INTO users (
                id,
                username,
                display_name,
                created_at,
                updated_at,
                is_active
            )
            VALUES (
                'legacy-user',
                'marie',
                'Marie',
                '2026-05-12T00:00:00Z',
                '2026-05-12T00:00:00Z',
                1
            );

            CREATE TABLE server_settings (
                key TEXT PRIMARY KEY,
                value TEXT NOT NULL,
                updated_at TEXT NOT NULL
            );
            INSERT INTO server_settings (key, value, updated_at)
            VALUES ('allow_mobile_registration', 'false', '2026-05-12T00:00:00Z');
            """
        )
        connection.commit()
    finally:
        connection.close()

    info = initialize_database(database_path)

    connection = connect_database(database_path)
    try:
        legacy_user = connection.execute(
            "SELECT username FROM users WHERE id = 'legacy-user'"
        ).fetchone()
        settings_columns = {
            row["name"]
            for row in connection.execute("PRAGMA table_info(server_settings)").fetchall()
        }
        table_names = {
            row["name"]
            for row in connection.execute(
                "SELECT name FROM sqlite_master WHERE type = 'table'"
            ).fetchall()
        }
        migration_rows = connection.execute(
            "SELECT name FROM schema_migrations ORDER BY name"
        ).fetchall()
    finally:
        connection.close()

    assert [migration.version for migration in info.applied_migrations] == [
        "0001",
        "0002",
        "0003",
    ]
    assert legacy_user["username"] == "marie"
    assert "value_type" in settings_columns
    assert REQUIRED_TABLES.issubset(table_names)
    assert {row["name"] for row in migration_rows} == {
        "0001_initial_schema",
        "w04_auth_users_sessions_devices",
        "0002_w14_sync_engine",
        "0003_validation_issue_group_metadata",
    }


def test_initialize_database_accepts_rebased_baseline_when_schema_is_current(tmp_path):
    database_path = tmp_path / "server.sqlite"
    initialize_database(database_path)

    connection = connect_database(database_path)
    try:
        connection.execute(
            """
            UPDATE schema_migrations
            SET checksum = 'legacy-local-checksum'
            WHERE name = '0001_initial_schema'
            """
        )
        connection.execute(
            """
            INSERT INTO schema_migrations (name, version, checksum, applied_at)
            VALUES ('001_w04_auth_schema', '001', 'legacy-auth-checksum', CURRENT_TIMESTAMP)
            """
        )
        connection.commit()
    finally:
        connection.close()

    info = initialize_database(database_path)

    connection = connect_database(database_path)
    try:
        baseline = connection.execute(
            """
            SELECT checksum
            FROM schema_migrations
            WHERE name = '0001_initial_schema'
            """
        ).fetchone()
        legacy_auth = connection.execute(
            """
            SELECT checksum
            FROM schema_migrations
            WHERE name = '001_w04_auth_schema'
            """
        ).fetchone()
    finally:
        connection.close()

    assert info.applied_migrations == ()
    assert baseline["checksum"] != "legacy-local-checksum"
    assert legacy_auth["checksum"] == "legacy-auth-checksum"


def test_initialize_database_accepts_legacy_baseline_with_missing_checksum(tmp_path):
    database_path = tmp_path / "server.sqlite"
    initialize_database(database_path)

    connection = connect_database(database_path)
    try:
        connection.execute(
            """
            UPDATE schema_migrations
            SET version = NULL, checksum = NULL
            WHERE name = '0001_initial_schema'
            """
        )
        connection.commit()
    finally:
        connection.close()

    info = initialize_database(database_path)

    connection = connect_database(database_path)
    try:
        baseline = connection.execute(
            """
            SELECT version, checksum
            FROM schema_migrations
            WHERE name = '0001_initial_schema'
            """
        ).fetchone()
    finally:
        connection.close()

    assert info.applied_migrations == ()
    assert baseline["version"] == "0001"
    assert baseline["checksum"]


def test_initialize_database_rejects_rebased_baseline_when_schema_is_incomplete(tmp_path):
    database_path = tmp_path / "server.sqlite"
    connection = sqlite3.connect(database_path)
    try:
        connection.executescript(
            """
            CREATE TABLE schema_migrations (
                name TEXT PRIMARY KEY,
                version TEXT,
                checksum TEXT,
                applied_at TEXT NOT NULL
            );
            INSERT INTO schema_migrations (name, version, checksum, applied_at)
            VALUES (
                '0001_initial_schema',
                '0001',
                'legacy-local-checksum',
                CURRENT_TIMESTAMP
            );
            """
        )
        connection.commit()
    finally:
        connection.close()

    with pytest.raises(MigrationError, match="Applied migration checksum changed"):
        initialize_database(database_path)


def test_failed_migration_does_not_leave_partial_schema(tmp_path):
    migrations_dir = tmp_path / "migrations"
    migrations_dir.mkdir()
    (migrations_dir / "0001_broken.sql").write_text(
        """
        CREATE TABLE partial_table (
            id TEXT PRIMARY KEY
        );
        INSERT INTO missing_table (id) VALUES ('boom');
        """,
        encoding="utf-8",
    )
    connection = connect_database(tmp_path / "server.sqlite")
    try:
        with pytest.raises(MigrationError, match="Failed to apply migration"):
            apply_migrations(connection, migrations_dir=migrations_dir)

        partial_table = connection.execute(
            """
            SELECT name
            FROM sqlite_master
            WHERE type = 'table' AND name = 'partial_table'
            """
        ).fetchone()
        migration_count = connection.execute(
            "SELECT COUNT(*) AS count FROM schema_migrations"
        ).fetchone()
    finally:
        connection.close()

    assert partial_table is None
    assert migration_count["count"] == 0


def test_repository_functions_preserve_content_user_state_separation(tmp_path):
    connection = connect_database(tmp_path / "server.sqlite")
    try:
        apply_migrations(connection)

        library = LibraryRepository(connection).create(
            name="Default French Library",
            library_id="default",
        )
        card = CardRepository(connection).create_noun(
            library_id=library.id,
            card_key="chat_fr",
            french_word="chat",
            gender="m",
            zh_translation="cat-zh",
            en_translation="cat",
            initial_familiarity=0,
        )
        user = UserRepository(connection).create(
            username="learner",
            display_name="Learner",
        )

        state = UserStateRepository(connection).upsert_card_state(
            user_id=user.id,
            card_key=card.card_key,
            familiarity=7,
            mastered=False,
        )

        card_columns = {
            row["name"]
            for row in connection.execute("PRAGMA table_info(cards)").fetchall()
        }
        stored_card = CardRepository(connection).get("chat_fr")
        stored_state = UserStateRepository(connection).get_card_state(
            user_id=user.id,
            card_key="chat_fr",
        )
    finally:
        connection.close()

    assert stored_card.initial_familiarity == 0
    assert state.familiarity == 7
    assert stored_state.familiarity == 7
    assert "familiarity" not in card_columns
    assert "mastered" not in card_columns


def test_repository_rejects_invalid_card_state_references(tmp_path):
    connection = connect_database(tmp_path / "server.sqlite")
    try:
        apply_migrations(connection)
        user = UserRepository(connection).create(
            username="learner",
            display_name="Learner",
        )

        with pytest.raises(sqlite3.IntegrityError):
            UserStateRepository(connection).upsert_card_state(
                user_id=user.id,
                card_key="missing_fr",
                familiarity=5,
            )
    finally:
        connection.close()


def test_server_settings_repository_defaults_and_updates(tmp_path):
    connection = connect_database(tmp_path / "server.sqlite")
    try:
        apply_migrations(connection)
        settings = SettingsRepository(connection)

        assert settings.get("allow_mobile_registration") == "true"

        settings.set("allow_mobile_registration", "false", "boolean")
        updated = settings.get("allow_mobile_registration")
    finally:
        connection.close()

    assert updated == "false"
