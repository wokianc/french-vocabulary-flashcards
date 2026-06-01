from __future__ import annotations

import io
import sqlite3
import zipfile
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app
from backend.app.services import backup_service as backup_service_module
from backend.app.services.backup_service import (
    BACKUP_PREFIX,
    BACKUP_SCHEMA_VERSION,
    RESTORE_CONFIRMATION,
    BackupService,
    BackupServiceError,
)


@pytest.fixture(autouse=True)
def clear_settings_cache_after_test():
    yield
    get_settings.cache_clear()


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _seed_content_and_user_state(data_dir: Path, familiarity: int = 8) -> None:
    connection = sqlite3.connect(data_dir / "server.sqlite")
    user_id = "user-backup"
    connection.execute(
        "INSERT OR REPLACE INTO libraries (id, name) VALUES (?, ?)",
        ("library-default", "Default Library"),
    )
    connection.execute(
        """
        INSERT OR REPLACE INTO cards
            (id, library_id, card_key, french_word, initial_familiarity)
        VALUES (?, ?, ?, ?, ?)
        """,
        ("card-chat", "library-default", "chat_fr", "chat", 0),
    )
    connection.execute(
        """
        INSERT OR REPLACE INTO users
            (id, username, display_name, is_active)
        VALUES (?, ?, ?, ?)
        """,
        (user_id, "marie", "Marie Curie", 1),
    )
    connection.execute(
        """
        INSERT OR REPLACE INTO user_card_states
            (id, user_id, card_key, familiarity, mastered, deleted)
        VALUES (?, ?, ?, ?, ?, ?)
        """,
        ("state-chat", user_id, "chat_fr", familiarity, 0, 0),
    )
    connection.commit()
    connection.close()


def _user_familiarity(data_dir: Path) -> int:
    connection = sqlite3.connect(data_dir / "server.sqlite")
    value = connection.execute(
        "SELECT familiarity FROM user_card_states WHERE id = 'state-chat'"
    ).fetchone()[0]
    connection.close()
    return int(value)


def _settings_theme(data_dir: Path) -> str:
    return (data_dir / "settings" / "local.json").read_text(encoding="utf-8")


def _valid_manifest_zip_bytes(
    data_dir: Path,
    *,
    database_bytes: bytes | None = None,
    extra_entries: dict[str, bytes] | None = None,
) -> bytes:
    archive_bytes = io.BytesIO()
    with zipfile.ZipFile(archive_bytes, "w") as archive:
        archive.writestr(
            "backup_manifest.json",
            f'{{"schema_version":{BACKUP_SCHEMA_VERSION}}}',
        )
        archive.writestr(
            "server.sqlite",
            database_bytes
            if database_bytes is not None
            else (data_dir / "server.sqlite").read_bytes(),
        )
        for name, content in (extra_entries or {}).items():
            archive.writestr(name, content)
    return archive_bytes.getvalue()


def test_backup_create_download_and_status_include_runtime_contents(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path)
        (tmp_path / "import_plans").mkdir(exist_ok=True)
        (tmp_path / "media" / "images").mkdir(parents=True)
        (tmp_path / "bundles").mkdir(exist_ok=True)
        (tmp_path / "libraries").mkdir(exist_ok=True)
        (tmp_path / "settings").mkdir(exist_ok=True)
        (tmp_path / "import_plans" / "daily.json").write_text("{}", encoding="utf-8")
        (tmp_path / "media" / "images" / "chat.jpg").write_bytes(b"image bytes")
        (tmp_path / "bundles" / "library.zip").write_bytes(b"bundle bytes")
        (tmp_path / "libraries" / "manifest.json").write_text("{}", encoding="utf-8")
        (tmp_path / "settings" / "local.json").write_text("{}", encoding="utf-8")

        create_response = client.post("/api/backups")
        status_response = client.get("/api/backups/status")

        assert create_response.status_code == 201
        created = create_response.json()["backup"]
        assert created["file_name"].startswith("french_vocab_backup_")
        assert created["download_url"] == f"/api/backups/{created['file_name']}"
        assert Path(created["file_path"]).is_file()

        with zipfile.ZipFile(created["file_path"]) as archive:
            names = set(archive.namelist())
            assert "backup_manifest.json" in names
            assert "server.sqlite" in names
            assert "import_plans/daily.json" in names
            assert "media/images/chat.jpg" in names
            assert "bundles/library.zip" in names
            assert "libraries/manifest.json" in names
            assert "settings/local.json" in names
            assert not any(name.startswith("backups/") for name in names)

        download_response = client.get(created["download_url"])
        assert download_response.status_code == 200
        assert download_response.headers["content-type"] == "application/zip"

        assert status_response.status_code == 200
        status = status_response.json()
        assert status["data_dir"] == str(tmp_path)
        assert status["database_path"] == str(tmp_path / "server.sqlite")
        assert status["backup_dir"] == str(tmp_path / "backups")
        assert status["restore_confirmation"] == RESTORE_CONFIRMATION
        assert status["max_restore_upload_bytes"] == 1024 * 1024 * 1024
        assert status["backups"][0]["file_name"] == created["file_name"]


def test_w01_p1_back_002_repeated_backups_do_not_archive_prior_backups(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path)
        (tmp_path / "media" / "images").mkdir(parents=True)
        (tmp_path / "settings").mkdir(exist_ok=True)
        (tmp_path / "media" / "images" / "chat.jpg").write_bytes(b"image bytes")
        (tmp_path / "settings" / "local.json").write_text("{}", encoding="utf-8")

        backups = [client.post("/api/backups").json()["backup"] for _ in range(3)]

    sizes = [backup["size_bytes"] for backup in backups]
    assert len({backup["file_name"] for backup in backups}) == 3
    assert max(sizes) <= min(sizes) + 4096

    for backup in backups:
        with zipfile.ZipFile(backup["file_path"]) as archive:
            names = archive.namelist()
            assert "server.sqlite" in names
            assert not any(name.startswith("backups/") for name in names)


def test_restore_requires_confirmation_and_restores_user_state(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path, familiarity=9)
        (tmp_path / "import_plans").mkdir(exist_ok=True)
        (tmp_path / "settings").mkdir(exist_ok=True)
        (tmp_path / "import_plans" / "daily.json").write_text(
            '{"name":"original"}',
            encoding="utf-8",
        )
        (tmp_path / "settings" / "local.json").write_text(
            '{"theme":"original"}',
            encoding="utf-8",
        )
        backup = client.post("/api/backups").json()["backup"]
        backup_bytes = Path(backup["file_path"]).read_bytes()

        _seed_content_and_user_state(tmp_path, familiarity=1)
        (tmp_path / "import_plans" / "daily.json").write_text(
            '{"name":"mutated"}',
            encoding="utf-8",
        )
        (tmp_path / "settings" / "local.json").write_text(
            '{"theme":"mutated"}',
            encoding="utf-8",
        )

        rejected = client.post(
            "/api/backups/restore",
            data={"confirmation": "RESTORE"},
            files={"backup_file": ("backup.zip", backup_bytes, "application/zip")},
        )
        assert rejected.status_code == 400
        assert _user_familiarity(tmp_path) == 1

        restored = client.post(
            "/api/backups/restore",
            data={"confirmation": RESTORE_CONFIRMATION},
            files={"backup_file": ("backup.zip", backup_bytes, "application/zip")},
        )

        assert restored.status_code == 200
        payload = restored.json()
        assert payload["status"] == "restored"
        assert "server.sqlite" in payload["restored_paths"]
        assert "import_plans" in payload["restored_paths"]
        assert "settings" in payload["restored_paths"]
        assert _user_familiarity(tmp_path) == 9
        assert (tmp_path / "import_plans" / "daily.json").read_text(
            encoding="utf-8"
        ) == '{"name":"original"}'
        assert (tmp_path / "settings" / "local.json").read_text(
            encoding="utf-8"
        ) == '{"theme":"original"}'


def test_create_backup_does_not_publish_partial_zip_when_archive_write_fails(
    tmp_path,
    monkeypatch,
):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path)
        settings = get_settings()
        service = BackupService(settings)

        def fail_archive_write(*_args, **_kwargs):
            raise RuntimeError("simulated archive failure")

        monkeypatch.setattr(
            backup_service_module,
            "_write_path_to_archive",
            fail_archive_write,
        )

        with pytest.raises(RuntimeError, match="simulated archive failure"):
            service.create_backup()

        assert list((tmp_path / "backups").glob(f"{BACKUP_PREFIX}*.zip")) == []


def test_restore_rolls_back_current_data_when_apply_fails(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path, familiarity=9)
        (tmp_path / "settings").mkdir(exist_ok=True)
        (tmp_path / "settings" / "local.json").write_text(
            '{"theme":"original"}',
            encoding="utf-8",
        )
        backup = client.post("/api/backups").json()["backup"]
        backup_bytes = Path(backup["file_path"]).read_bytes()

        _seed_content_and_user_state(tmp_path, familiarity=2)
        (tmp_path / "settings" / "local.json").write_text(
            '{"theme":"mutated"}',
            encoding="utf-8",
        )
        settings = get_settings()
        service = BackupService(settings)
        original_copy_path = backup_service_module._copy_path

        def fail_on_settings_copy(source: Path, destination: Path) -> None:
            if destination.name == "settings":
                raise RuntimeError("simulated restore failure")
            original_copy_path(source, destination)

        monkeypatch.setattr(backup_service_module, "_copy_path", fail_on_settings_copy)

        with pytest.raises(BackupServiceError, match="rolled back"):
            service.restore_backup(
                backup_bytes,
                confirmation=RESTORE_CONFIRMATION,
            )

        assert _user_familiarity(tmp_path) == 2
        assert _settings_theme(tmp_path) == '{"theme":"mutated"}'


def test_restore_service_accepts_staged_backup_file_path(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path, familiarity=7)
        backup = client.post("/api/backups").json()["backup"]
        backup_path = Path(backup["file_path"])

        _seed_content_and_user_state(tmp_path, familiarity=3)
        restored = BackupService(get_settings()).restore_backup_file(
            backup_path,
            confirmation=RESTORE_CONFIRMATION,
        )

        assert restored.status == "restored"
        assert "server.sqlite" in restored.restored_paths
        assert _user_familiarity(tmp_path) == 7


def test_restore_rejects_invalid_manifest_before_apply(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path, familiarity=5)
        invalid_manifest_backup = io.BytesIO()
        with zipfile.ZipFile(invalid_manifest_backup, "w") as archive:
            archive.writestr("backup_manifest.json", "{}")
            archive.write(tmp_path / "server.sqlite", "server.sqlite")

        response = client.post(
            "/api/backups/restore",
            data={"confirmation": RESTORE_CONFIRMATION},
            files={
                "backup_file": (
                    "invalid-manifest.zip",
                    invalid_manifest_backup.getvalue(),
                    "application/zip",
                )
            },
        )

        assert response.status_code == 400
        assert response.json()["detail"] == (
            "Backup manifest schema version is not supported."
        )
        assert _user_familiarity(tmp_path) == 5


def test_status_initializes_settings_runtime_directory(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    with client:
        response = client.get("/api/backups/status")

        assert response.status_code == 200
        assert "settings" in response.json()["restorable_roots"]
        assert (tmp_path / "settings").is_dir()


def test_restore_rejects_zip_path_traversal(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    with client:
        malicious = io.BytesIO()
        with zipfile.ZipFile(malicious, "w") as archive:
            archive.writestr("backup_manifest.json", "{}")
            archive.writestr("server.sqlite", b"not a database")
            archive.writestr("../evil.txt", "owned")
        malicious.seek(0)

        response = client.post(
            "/api/backups/restore",
            data={"confirmation": RESTORE_CONFIRMATION},
            files={
                "backup_file": ("malicious.zip", malicious.getvalue(), "application/zip")
            },
        )

        assert response.status_code == 400
        assert "Unsafe backup entry" in response.json()["detail"]
        assert not (tmp_path.parent / "evil.txt").exists()


@pytest.mark.parametrize(
    ("case_name", "confirmation", "archive_factory", "expected_status", "expected_detail"),
    [
        (
            "invalid-zip",
            RESTORE_CONFIRMATION,
            lambda data_dir, backup_bytes: b"this is not a zip archive",
            400,
            "Backup file is not a valid ZIP archive.",
        ),
        (
            "traversal-zip",
            RESTORE_CONFIRMATION,
            lambda data_dir, backup_bytes: _valid_manifest_zip_bytes(
                data_dir,
                extra_entries={"../evil.txt": b"owned"},
            ),
            400,
            "Unsafe backup entry",
        ),
        (
            "corrupt-sqlite",
            RESTORE_CONFIRMATION,
            lambda data_dir, backup_bytes: _valid_manifest_zip_bytes(
                data_dir,
                database_bytes=b"not a sqlite database",
            ),
            400,
            "Backup server.sqlite is not a valid SQLite database.",
        ),
        (
            "wrong-phrase",
            "RESTORE",
            lambda data_dir, backup_bytes: backup_bytes,
            400,
            "Restore confirmation does not match.",
        ),
    ],
)
def test_w01_p0_back_001_invalid_restore_inputs_do_not_apply_runtime_changes(
    tmp_path,
    monkeypatch,
    case_name,
    confirmation,
    archive_factory,
    expected_status,
    expected_detail,
):
    client = _client(tmp_path, monkeypatch)
    with client:
        _seed_content_and_user_state(tmp_path, familiarity=9)
        (tmp_path / "settings").mkdir(exist_ok=True)
        (tmp_path / "settings" / "local.json").write_text(
            '{"theme":"backup"}',
            encoding="utf-8",
        )
        backup_bytes = Path(client.post("/api/backups").json()["backup"]["file_path"]).read_bytes()

        _seed_content_and_user_state(tmp_path, familiarity=4)
        (tmp_path / "settings" / "local.json").write_text(
            '{"theme":"current"}',
            encoding="utf-8",
        )
        before_database_bytes = (tmp_path / "server.sqlite").read_bytes()
        before_backup_names = sorted(path.name for path in (tmp_path / "backups").glob("*.zip"))

        response = client.post(
            "/api/backups/restore",
            data={"confirmation": confirmation},
            files={
                "backup_file": (
                    f"{case_name}.zip",
                    archive_factory(tmp_path, backup_bytes),
                    "application/zip",
                )
            },
        )

        assert response.status_code == expected_status
        assert expected_detail in response.json()["detail"]
        assert _user_familiarity(tmp_path) == 4
        assert _settings_theme(tmp_path) == '{"theme":"current"}'
        assert (tmp_path / "server.sqlite").read_bytes() == before_database_bytes
        assert sorted(path.name for path in (tmp_path / "backups").glob("*.zip")) == (
            before_backup_names
        )
        assert not (tmp_path.parent / "evil.txt").exists()
        assert not [
            path
            for path in (tmp_path / "backups").iterdir()
            if path.name.startswith(
                (".restore_upload_", ".restore_staging_", ".restore_rollback_")
            )
        ]


def test_restore_rejects_oversized_upload_before_zip_parsing(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_MAX_BACKUP_RESTORE_BYTES", "4")
    client = _client(tmp_path, monkeypatch)
    with client:
        response = client.post(
            "/api/backups/restore",
            data={"confirmation": RESTORE_CONFIRMATION},
            files={"backup_file": ("backup.zip", b"12345", "application/zip")},
        )

        assert response.status_code == 413
        assert response.json()["detail"] == (
            "Backup ZIP exceeds configured restore upload limit: maximum is 4 bytes."
        )


def test_restore_rejects_backup_zip_entry_count_limit(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_MAX_ZIP_ENTRIES", "1")
    client = _client(tmp_path, monkeypatch)
    with client:
        archive_bytes = io.BytesIO()
        with zipfile.ZipFile(archive_bytes, "w") as archive:
            archive.writestr("backup_manifest.json", "{}")
            archive.writestr("server.sqlite", b"not a database")

        response = client.post(
            "/api/backups/restore",
            data={"confirmation": RESTORE_CONFIRMATION},
            files={"backup_file": ("backup.zip", archive_bytes.getvalue(), "application/zip")},
        )

        assert response.status_code == 400
        assert response.json()["detail"] == (
            "Backup archive contains too many entries: 2 received, maximum is 1."
        )


def test_backup_admin_routes_reject_non_local_clients(tmp_path, monkeypatch):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    client = TestClient(create_app(), client=("192.168.1.23", 54321))

    response = client.post("/api/backups")

    assert response.status_code == 403
    assert response.json()["detail"] == (
        "Admin actions are only available from localhost until "
        "admin login is implemented."
    )
