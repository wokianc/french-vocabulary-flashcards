from __future__ import annotations

import hashlib
import json
import shutil
import sqlite3
from contextlib import contextmanager
from dataclasses import dataclass
from datetime import UTC, datetime
from http import HTTPStatus
from pathlib import Path, PurePosixPath
from threading import Lock
from uuid import uuid4
from zipfile import ZIP_DEFLATED, ZipFile

from backend.app.config import ServerSettings
from backend.app.db.connection import open_connection, transaction
from backend.app.db.migrations import initialize_database
from backend.app.schemas.library_build import (
    LibraryBuildCard,
    LibraryBuildMediaAsset,
    LibraryBuildRequest,
    LibraryBuildWarning,
    LibraryManifestResponse,
)
from backend.app.services.storage_paths import LocalStoragePaths, StoragePathError


BUNDLE_FORMAT_VERSION = "w12.content-sqlite.v1"
BUNDLE_URL = "/api/library/bundle"
CONTENT_DATABASE_NAME = "content.sqlite"
MANIFEST_NAME = "manifest.json"
IMAGE_ROLES = {"image"}
AUDIO_ROLES = {"word_audio", "example1_audio", "example2_audio"}
_BUILD_LOCKS_GUARD = Lock()
_BUILD_LOCKS: dict[str, Lock] = {}


class LibraryBuildError(Exception):
    def __init__(self, status_code: int, detail: str) -> None:
        self.status_code = status_code
        self.detail = detail
        super().__init__(detail)


@dataclass(frozen=True)
class ProcessedMediaAsset:
    card_key: str
    asset_type: str
    asset_role: str
    asset_index: int
    original_filename: str
    bundle_relative_path: str | None
    source_path: Path | None
    sha256: str | None
    mime_type: str | None
    size_bytes: int
    is_missing: bool


@dataclass(frozen=True)
class LibraryBuildResult:
    library_id: str
    version: str
    manifest: LibraryManifestResponse
    bundle_path: str
    bundle_size_bytes: int
    bundle_sha256: str
    warnings: list[LibraryBuildWarning]


@dataclass(frozen=True)
class ActiveLibraryBundle:
    manifest: dict
    bundle_path: Path
    bundle_sha256: str


@contextmanager
def _library_build_lock(library_id: str):
    with _BUILD_LOCKS_GUARD:
        lock = _BUILD_LOCKS.setdefault(library_id, Lock())
    lock.acquire()
    try:
        yield
    finally:
        lock.release()


def get_active_library_version(settings: ServerSettings) -> str:
    active = get_active_library_bundle(settings)
    if active is None:
        return "not_built"
    return str(active.manifest["version"])


def get_active_library_bundle(settings: ServerSettings) -> ActiveLibraryBundle | None:
    initialize_database(settings)
    storage = LocalStoragePaths(settings.data_dir)
    connection = open_connection(settings.database_path)
    try:
        row = connection.execute(
            """
            SELECT
                libraries.id AS library_id,
                libraries.name AS library_name,
                library_versions.version,
                library_versions.manifest_json,
                library_versions.bundle_path,
                library_versions.bundle_sha256,
                library_versions.group_count,
                library_versions.card_count,
                library_versions.asset_count,
                library_versions.created_at
            FROM libraries
            JOIN library_versions ON library_versions.id = libraries.active_version_id
            WHERE libraries.id = (
                SELECT value
                FROM server_settings
                WHERE key = 'active_library_id'
            )
            """
        ).fetchone()
    finally:
        connection.close()

    if row is None:
        return None

    try:
        bundle_path = storage.resolve_runtime_path(row["bundle_path"])
    except StoragePathError:
        return None
    if not bundle_path.is_file():
        return None

    manifest = json.loads(row["manifest_json"])
    if not isinstance(manifest, dict):
        manifest = {}
    manifest.setdefault("library_id", row["library_id"])
    manifest.setdefault("library_name", row["library_name"])
    manifest.setdefault("version", row["version"])
    manifest.setdefault("library_version", manifest["version"])
    manifest.setdefault("generated_at", row["created_at"])
    manifest.setdefault("format_version", BUNDLE_FORMAT_VERSION)
    manifest.setdefault("group_count", int(row["group_count"]))
    manifest.setdefault("card_count", int(row["card_count"]))
    manifest.setdefault("asset_count", int(row["asset_count"]))
    manifest.setdefault("bundle_sha256", row["bundle_sha256"])
    manifest.setdefault("bundle_url", BUNDLE_URL)

    return ActiveLibraryBundle(
        manifest=manifest,
        bundle_path=bundle_path,
        bundle_sha256=row["bundle_sha256"],
    )


class LibraryBuildService:
    def __init__(self, settings: ServerSettings) -> None:
        self._settings = settings
        self._storage = LocalStoragePaths(settings.data_dir)

    def build(self, request: LibraryBuildRequest) -> LibraryBuildResult:
        with _library_build_lock(request.library_id):
            initialize_database(self._settings)
            self._validate_request(request)

            created_at = datetime.now(UTC)
            processed_assets, warnings = self._process_media_assets(request)
            version_hash = _build_version_hash(
                request=request,
                processed_assets=processed_assets,
                created_at=created_at,
            )
            version = f"{created_at.strftime('%Y%m%dT%H%M%SZ')}_{version_hash[:8]}"
            try:
                library_dir = self._storage.library_version_dir(request.library_id, version)
                bundle_relative_path = self._storage.bundle_relative_path(
                    request.library_id, version
                )
                bundle_path = self._storage.resolve_runtime_path(bundle_relative_path)
            except StoragePathError as exc:
                raise LibraryBuildError(HTTPStatus.BAD_REQUEST, str(exc)) from exc
            temp_dir = library_dir.with_name(f"{library_dir.name}.tmp-{uuid4().hex[:8]}")

            manifest_without_checksum = _manifest_response(
                request=request,
                version=version,
                created_at=created_at,
                asset_count=sum(1 for asset in processed_assets if not asset.is_missing),
                bundle_size_bytes=0,
                bundle_sha256="",
            )

            try:
                temp_dir.mkdir(parents=True, exist_ok=False)
                content_db_path = temp_dir / CONTENT_DATABASE_NAME
                _write_content_database(content_db_path, request, processed_assets)
                _copy_assets(temp_dir, processed_assets)
                _write_json(temp_dir / MANIFEST_NAME, manifest_without_checksum.model_dump())

                bundle_path.parent.mkdir(parents=True, exist_ok=True)
                _write_bundle(temp_dir, bundle_path)
                bundle_sha256 = _sha256_file(bundle_path)
                bundle_size = bundle_path.stat().st_size

                manifest = _manifest_response(
                    request=request,
                    version=version,
                    created_at=created_at,
                    asset_count=sum(1 for asset in processed_assets if not asset.is_missing),
                    bundle_size_bytes=bundle_size,
                    bundle_sha256=bundle_sha256,
                )
                _write_json(library_dir / MANIFEST_NAME, manifest.model_dump())
                _record_active_library_version(
                    settings=self._settings,
                    request=request,
                    version=version,
                    manifest=manifest,
                    bundle_relative_path=bundle_relative_path.as_posix(),
                    bundle_sha256=bundle_sha256,
                    processed_assets=processed_assets,
                )
            except Exception:
                if bundle_path.exists():
                    bundle_path.unlink()
                raise
            finally:
                shutil.rmtree(temp_dir, ignore_errors=True)

            return LibraryBuildResult(
                library_id=request.library_id,
                version=version,
                manifest=manifest,
                bundle_path=bundle_relative_path.as_posix(),
                bundle_size_bytes=bundle_size,
                bundle_sha256=bundle_sha256,
                warnings=warnings,
            )

    def _validate_request(self, request: LibraryBuildRequest) -> None:
        if request.validation_error_count > 0:
            raise LibraryBuildError(
                HTTPStatus.CONFLICT,
                "Cannot build library while validation errors remain.",
            )
        if not request.cards:
            raise LibraryBuildError(HTTPStatus.BAD_REQUEST, "At least one card is required.")
        if not request.groups:
            raise LibraryBuildError(HTTPStatus.BAD_REQUEST, "At least one mobile group is required.")

        card_keys: set[str] = set()
        for card in request.cards:
            if card.card_key in card_keys:
                raise LibraryBuildError(
                    HTTPStatus.BAD_REQUEST,
                    f"Duplicate card_key in library content: {card.card_key}",
                )
            if not card.card_key.endswith("_fr"):
                raise LibraryBuildError(
                    HTTPStatus.BAD_REQUEST,
                    f"card_key must end with '_fr': {card.card_key}",
                )
            card_keys.add(card.card_key)

        group_ids: set[str] = set()
        for group in request.groups:
            if group.group_id in group_ids:
                raise LibraryBuildError(
                    HTTPStatus.BAD_REQUEST,
                    f"Duplicate mobile group id: {group.group_id}",
                )
            group_ids.add(group.group_id)

            seen_in_group: set[str] = set()
            for card_key in group.card_keys:
                if card_key in seen_in_group:
                    raise LibraryBuildError(
                        HTTPStatus.BAD_REQUEST,
                        f"Duplicate card_key in group '{group.name}': {card_key}",
                    )
                if card_key not in card_keys:
                    raise LibraryBuildError(
                        HTTPStatus.BAD_REQUEST,
                        f"Group '{group.name}' references unknown card_key: {card_key}",
                    )
                seen_in_group.add(card_key)

        for card in request.cards:
            for asset in card.media_assets:
                _validate_media_asset(asset)

    def _process_media_assets(
        self,
        request: LibraryBuildRequest,
    ) -> tuple[list[ProcessedMediaAsset], list[LibraryBuildWarning]]:
        processed: list[ProcessedMediaAsset] = []
        warnings: list[LibraryBuildWarning] = []

        for card in request.cards:
            for asset in card.media_assets:
                source_path = _resolve_media_source_path(
                    self._storage,
                    asset.source_path,
                )
                if source_path is None or not source_path.is_file():
                    processed.append(
                        ProcessedMediaAsset(
                            card_key=card.card_key,
                            asset_type=asset.asset_type,
                            asset_role=asset.asset_role,
                            asset_index=asset.asset_index,
                            original_filename=asset.original_filename,
                            bundle_relative_path=None,
                            source_path=None,
                            sha256=None,
                            mime_type=asset.mime_type,
                            size_bytes=0,
                            is_missing=True,
                        )
                    )
                    warnings.append(
                        LibraryBuildWarning(
                            issue_type=(
                                "missing_image_warning"
                                if asset.asset_type == "image"
                                else "missing_audio_warning"
                            ),
                            message=(
                                "Media file is missing and was recorded as unavailable: "
                                f"{asset.original_filename}"
                            ),
                            card_key=card.card_key,
                            field_name=asset.asset_role,
                        )
                    )
                    continue

                computed_sha256 = _sha256_file(source_path)
                if asset.sha256 and asset.sha256.lower() != computed_sha256:
                    raise LibraryBuildError(
                        HTTPStatus.BAD_REQUEST,
                        "Media checksum mismatch for "
                        f"{card.card_key}/{asset.original_filename}",
                    )

                bundle_relative_path = _bundle_asset_path(asset)
                processed.append(
                    ProcessedMediaAsset(
                        card_key=card.card_key,
                        asset_type=asset.asset_type,
                        asset_role=asset.asset_role,
                        asset_index=asset.asset_index,
                        original_filename=asset.original_filename,
                        bundle_relative_path=bundle_relative_path,
                        source_path=source_path,
                        sha256=computed_sha256,
                        mime_type=asset.mime_type,
                        size_bytes=source_path.stat().st_size,
                        is_missing=False,
                    )
                )

        return processed, warnings


def _validate_media_asset(asset: LibraryBuildMediaAsset) -> None:
    if asset.asset_type == "image" and asset.asset_role not in IMAGE_ROLES:
        raise LibraryBuildError(
            HTTPStatus.BAD_REQUEST,
            f"Image media asset role must be 'image': {asset.asset_role}",
        )
    if asset.asset_type == "audio" and asset.asset_role not in AUDIO_ROLES:
        raise LibraryBuildError(
            HTTPStatus.BAD_REQUEST,
            f"Audio media asset role is not allowed: {asset.asset_role}",
        )

    if asset.source_path is not None:
        _validate_relative_or_child_path(asset.source_path)
    if asset.relative_path is not None:
        _validate_relative_or_child_path(asset.relative_path)


def _validate_relative_or_child_path(value: str) -> None:
    normalized = value.replace("\\", "/").strip()
    if not normalized:
        raise LibraryBuildError(HTTPStatus.BAD_REQUEST, "Media paths cannot be empty.")
    if PurePosixPath(normalized).is_absolute() or normalized.startswith("/"):
        return
    for part in PurePosixPath(normalized).parts:
        if part == "..":
            raise LibraryBuildError(
                HTTPStatus.BAD_REQUEST,
                "Media source path cannot escape the server data directory.",
            )
        if ":" in part:
            raise LibraryBuildError(
                HTTPStatus.BAD_REQUEST,
                "Media source path cannot contain drive or stream separators.",
            )


def _resolve_media_source_path(
    storage: LocalStoragePaths,
    raw_source_path: str | None,
) -> Path | None:
    if not raw_source_path:
        return None

    try:
        return storage.resolve_runtime_path(raw_source_path)
    except StoragePathError as exc:
        raise LibraryBuildError(
            HTTPStatus.BAD_REQUEST,
            "Media source path cannot escape the server data directory.",
        ) from exc


def _bundle_asset_path(asset: LibraryBuildMediaAsset) -> str:
    type_root = "images" if asset.asset_type == "image" else "audio"
    raw_relative = asset.relative_path or asset.original_filename
    safe_relative = _safe_posix_relative_path(raw_relative)
    return f"assets/{type_root}/{safe_relative}"


def _safe_posix_relative_path(value: str) -> str:
    normalized = value.replace("\\", "/").strip().lstrip("/")
    parts: list[str] = []
    for part in PurePosixPath(normalized).parts:
        if part in {"", "."}:
            continue
        if part == ".." or ":" in part:
            raise LibraryBuildError(
                HTTPStatus.BAD_REQUEST,
                "Media relative path is unsafe.",
            )
        parts.append(part)
    if not parts:
        raise LibraryBuildError(HTTPStatus.BAD_REQUEST, "Media relative path is empty.")
    return PurePosixPath(*parts).as_posix()


def _write_content_database(
    database_path: Path,
    request: LibraryBuildRequest,
    processed_assets: list[ProcessedMediaAsset],
) -> None:
    connection = sqlite3.connect(database_path)
    try:
        connection.executescript(
            """
            PRAGMA foreign_keys = ON;

            CREATE TABLE mobile_groups (
                id TEXT PRIMARY KEY,
                name TEXT NOT NULL,
                sort_order INTEGER NOT NULL
            );

            CREATE TABLE cards (
                card_key TEXT PRIMARY KEY,
                word_type TEXT NOT NULL,
                french_word TEXT NOT NULL,
                zh_translation TEXT,
                en_translation TEXT,
                concept_explanation TEXT,
                initial_familiarity INTEGER NOT NULL,
                source_excel_file TEXT,
                source_sheet_name TEXT,
                source_row_number INTEGER
            );

            CREATE TABLE noun_details (
                card_key TEXT PRIMARY KEY,
                gender TEXT NOT NULL,
                masc_singular TEXT NOT NULL,
                masc_plural TEXT NOT NULL,
                fem_singular TEXT NOT NULL,
                fem_plural TEXT NOT NULL,
                FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE
            );

            CREATE TABLE examples (
                id TEXT PRIMARY KEY,
                card_key TEXT NOT NULL,
                example_index INTEGER NOT NULL,
                fr_text TEXT,
                zh_text TEXT,
                en_text TEXT,
                FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
                UNIQUE (card_key, example_index)
            );

            CREATE TABLE media_assets (
                card_key TEXT NOT NULL,
                asset_type TEXT NOT NULL,
                asset_role TEXT NOT NULL,
                asset_index INTEGER NOT NULL,
                original_filename TEXT NOT NULL,
                relative_path TEXT,
                sha256 TEXT,
                mime_type TEXT,
                size_bytes INTEGER NOT NULL,
                is_missing INTEGER NOT NULL,
                PRIMARY KEY (card_key, asset_role, asset_index),
                FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE
            );

            CREATE TABLE card_group_memberships (
                mobile_group_id TEXT NOT NULL,
                card_key TEXT NOT NULL,
                sort_order INTEGER NOT NULL,
                PRIMARY KEY (mobile_group_id, card_key),
                FOREIGN KEY (mobile_group_id) REFERENCES mobile_groups(id) ON DELETE CASCADE,
                FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE
            );
            """
        )

        for group in sorted(request.groups, key=lambda item: item.sort_order):
            connection.execute(
                "INSERT INTO mobile_groups (id, name, sort_order) VALUES (?, ?, ?)",
                (group.group_id, group.name, group.sort_order),
            )

        for card in request.cards:
            connection.execute(
                """
                INSERT INTO cards (
                    card_key,
                    word_type,
                    french_word,
                    zh_translation,
                    en_translation,
                    concept_explanation,
                    initial_familiarity,
                    source_excel_file,
                    source_sheet_name,
                    source_row_number
                )
                VALUES (?, 'noun', ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                _card_values(card),
            )
            connection.execute(
                """
                INSERT INTO noun_details (
                    card_key,
                    gender,
                    masc_singular,
                    masc_plural,
                    fem_singular,
                    fem_plural
                )
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (
                    card.card_key,
                    card.gender,
                    card.masc_singular,
                    card.masc_plural,
                    card.fem_singular,
                    card.fem_plural,
                ),
            )
            _insert_examples(connection, card)

        for group in request.groups:
            for sort_order, card_key in enumerate(group.card_keys, start=1):
                connection.execute(
                    """
                    INSERT INTO card_group_memberships (
                        mobile_group_id,
                        card_key,
                        sort_order
                    )
                    VALUES (?, ?, ?)
                    """,
                    (group.group_id, card_key, sort_order),
                )

        for asset in processed_assets:
            connection.execute(
                """
                INSERT INTO media_assets (
                    card_key,
                    asset_type,
                    asset_role,
                    asset_index,
                    original_filename,
                    relative_path,
                    sha256,
                    mime_type,
                    size_bytes,
                    is_missing
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                _media_values(asset),
            )

        connection.commit()
    finally:
        connection.close()


def _copy_assets(temp_dir: Path, processed_assets: list[ProcessedMediaAsset]) -> None:
    for asset in processed_assets:
        if asset.is_missing or asset.source_path is None or asset.bundle_relative_path is None:
            continue
        target_path = temp_dir / asset.bundle_relative_path
        target_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(asset.source_path, target_path)


def _write_bundle(source_dir: Path, bundle_path: Path) -> None:
    with ZipFile(bundle_path, "w", compression=ZIP_DEFLATED) as archive:
        for path in sorted(source_dir.rglob("*")):
            if path.is_file():
                archive.write(path, path.relative_to(source_dir).as_posix())


def _record_active_library_version(
    *,
    settings: ServerSettings,
    request: LibraryBuildRequest,
    version: str,
    manifest: LibraryManifestResponse,
    bundle_relative_path: str,
    bundle_sha256: str,
    processed_assets: list[ProcessedMediaAsset],
) -> None:
    version_id = str(uuid4())
    now = manifest.created_at
    current_card_keys = [card.card_key for card in request.cards]
    current_group_ids = [group.group_id for group in request.groups]

    with transaction(settings.database_path) as connection:
        connection.execute(
            """
            INSERT INTO libraries (id, name, created_at, updated_at)
            VALUES (?, ?, ?, ?)
            ON CONFLICT(id) DO UPDATE SET
                name = excluded.name,
                updated_at = excluded.updated_at
            """,
            (request.library_id, request.library_name, now, now),
        )

        _archive_missing_cards(connection, request.library_id, current_card_keys, now)
        _delete_removed_groups(connection, request.library_id, current_group_ids)
        for card in request.cards:
            _upsert_card(connection, request.library_id, card, now)
            _upsert_noun_details(connection, card)
            connection.execute("DELETE FROM examples WHERE card_key = ?", (card.card_key,))
            _insert_examples(connection, card)
            connection.execute("DELETE FROM media_assets WHERE card_key = ?", (card.card_key,))

        for asset in processed_assets:
            connection.execute(
                """
                INSERT INTO media_assets (
                    id,
                    card_key,
                    asset_type,
                    asset_role,
                    asset_index,
                    original_filename,
                    relative_path,
                    sha256,
                    mime_type,
                    size_bytes,
                    is_missing,
                    created_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (str(uuid4()), *_media_values(asset), now),
            )

        for group in request.groups:
            connection.execute(
                """
                INSERT INTO mobile_groups (
                    id,
                    library_id,
                    name,
                    sort_order,
                    created_at,
                    updated_at
                )
                VALUES (?, ?, ?, ?, ?, ?)
                ON CONFLICT(id) DO UPDATE SET
                    library_id = excluded.library_id,
                    name = excluded.name,
                    sort_order = excluded.sort_order,
                    updated_at = excluded.updated_at
                """,
                (group.group_id, request.library_id, group.name, group.sort_order, now, now),
            )

        _replace_current_memberships(connection, current_group_ids, request)

        connection.execute(
            """
            INSERT INTO library_versions (
                id,
                library_id,
                version,
                manifest_json,
                bundle_path,
                bundle_sha256,
                group_count,
                card_count,
                asset_count,
                created_at
            )
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                version_id,
                request.library_id,
                version,
                json.dumps(manifest.model_dump(), ensure_ascii=False, sort_keys=True),
                bundle_relative_path,
                bundle_sha256,
                manifest.group_count,
                manifest.card_count,
                manifest.asset_count,
                now,
            ),
        )
        connection.execute(
            """
            UPDATE libraries
            SET active_version_id = ?, updated_at = ?
            WHERE id = ?
            """,
            (version_id, now, request.library_id),
        )
        connection.execute(
            """
            INSERT INTO server_settings (key, value, value_type, updated_at)
            VALUES ('active_library_id', ?, 'string', ?)
            ON CONFLICT(key) DO UPDATE SET
                value = excluded.value,
                value_type = excluded.value_type,
                updated_at = excluded.updated_at
            """,
            (request.library_id, now),
        )


def _archive_missing_cards(
    connection: sqlite3.Connection,
    library_id: str,
    current_card_keys: list[str],
    now: str,
) -> None:
    placeholders = ",".join("?" for _ in current_card_keys)
    connection.execute(
        f"""
        UPDATE cards
        SET is_archived = 1, updated_at = ?
        WHERE library_id = ?
          AND card_key NOT IN ({placeholders})
        """,
        (now, library_id, *current_card_keys),
        )


def _delete_removed_groups(
    connection: sqlite3.Connection,
    library_id: str,
    current_group_ids: list[str],
) -> None:
    placeholders = ",".join("?" for _ in current_group_ids)
    connection.execute(
        f"""
        DELETE FROM mobile_groups
        WHERE library_id = ?
          AND id NOT IN ({placeholders})
        """,
        (library_id, *current_group_ids),
    )


def _upsert_card(
    connection: sqlite3.Connection,
    library_id: str,
    card: LibraryBuildCard,
    now: str,
) -> None:
    connection.execute(
        """
        INSERT INTO cards (
            id,
            library_id,
            card_key,
            word_type,
            french_word,
            zh_translation,
            en_translation,
            concept_explanation,
            initial_familiarity,
            source_excel_file,
            source_sheet_name,
            source_row_number,
            is_archived,
            created_at,
            updated_at
        )
        VALUES (?, ?, ?, 'noun', ?, ?, ?, ?, ?, ?, ?, ?, 0, ?, ?)
        ON CONFLICT(card_key) DO UPDATE SET
            library_id = excluded.library_id,
            word_type = excluded.word_type,
            french_word = excluded.french_word,
            zh_translation = excluded.zh_translation,
            en_translation = excluded.en_translation,
            concept_explanation = excluded.concept_explanation,
            initial_familiarity = excluded.initial_familiarity,
            source_excel_file = excluded.source_excel_file,
            source_sheet_name = excluded.source_sheet_name,
            source_row_number = excluded.source_row_number,
            is_archived = 0,
            updated_at = excluded.updated_at
        """,
        (str(uuid4()), library_id, *_card_values(card), now, now),
    )


def _upsert_noun_details(connection: sqlite3.Connection, card: LibraryBuildCard) -> None:
    connection.execute(
        """
        INSERT INTO noun_details (
            card_key,
            gender,
            masc_singular,
            masc_plural,
            fem_singular,
            fem_plural
        )
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(card_key) DO UPDATE SET
            gender = excluded.gender,
            masc_singular = excluded.masc_singular,
            masc_plural = excluded.masc_plural,
            fem_singular = excluded.fem_singular,
            fem_plural = excluded.fem_plural
        """,
        (
            card.card_key,
            card.gender,
            card.masc_singular,
            card.masc_plural,
            card.fem_singular,
            card.fem_plural,
        ),
    )


def _insert_examples(connection: sqlite3.Connection, card: LibraryBuildCard) -> None:
    examples = (
        (1, card.example1_fr, card.example1_zh, card.example1_en),
        (2, card.example2_fr, card.example2_zh, card.example2_en),
    )
    for example_index, fr_text, zh_text, en_text in examples:
        if not any((fr_text, zh_text, en_text)):
            continue
        connection.execute(
            """
            INSERT INTO examples (
                id,
                card_key,
                example_index,
                fr_text,
                zh_text,
                en_text
            )
            VALUES (?, ?, ?, ?, ?, ?)
            """,
            (str(uuid4()), card.card_key, example_index, fr_text, zh_text, en_text),
        )


def _replace_current_memberships(
    connection: sqlite3.Connection,
    current_group_ids: list[str],
    request: LibraryBuildRequest,
) -> None:
    placeholders = ",".join("?" for _ in current_group_ids)
    connection.execute(
        f"DELETE FROM card_group_memberships WHERE mobile_group_id IN ({placeholders})",
        tuple(current_group_ids),
    )

    for group in request.groups:
        for sort_order, card_key in enumerate(group.card_keys, start=1):
            connection.execute(
                """
                INSERT INTO card_group_memberships (
                    id,
                    mobile_group_id,
                    card_key,
                    source_row_number,
                    sort_order,
                    created_at
                )
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (
                    str(uuid4()),
                    group.group_id,
                    card_key,
                    _card_map(request)[card_key].source_row_number,
                    sort_order,
                    datetime.now(UTC).isoformat(),
                ),
            )


def _card_map(request: LibraryBuildRequest) -> dict[str, LibraryBuildCard]:
    return {card.card_key: card for card in request.cards}


def _card_values(card: LibraryBuildCard) -> tuple:
    return (
        card.card_key,
        card.french_word,
        card.zh_translation,
        card.en_translation,
        card.concept_explanation,
        card.initial_familiarity,
        card.source_excel_file,
        card.source_sheet_name,
        card.source_row_number,
    )


def _media_values(asset: ProcessedMediaAsset) -> tuple:
    return (
        asset.card_key,
        asset.asset_type,
        asset.asset_role,
        asset.asset_index,
        asset.original_filename,
        asset.bundle_relative_path,
        asset.sha256,
        asset.mime_type,
        asset.size_bytes,
        int(asset.is_missing),
    )


def _manifest_response(
    *,
    request: LibraryBuildRequest,
    version: str,
    created_at: datetime,
    asset_count: int,
    bundle_size_bytes: int,
    bundle_sha256: str,
) -> LibraryManifestResponse:
    return LibraryManifestResponse(
        library_id=request.library_id,
        library_name=request.library_name,
        version=version,
        created_at=created_at.isoformat(),
        group_count=len(request.groups),
        card_count=len(request.cards),
        asset_count=asset_count,
        bundle_size_bytes=bundle_size_bytes,
        bundle_sha256=bundle_sha256,
        bundle_url=BUNDLE_URL,
        format_version=BUNDLE_FORMAT_VERSION,
        content_database=CONTENT_DATABASE_NAME,
    )


def _build_version_hash(
    *,
    request: LibraryBuildRequest,
    processed_assets: list[ProcessedMediaAsset],
    created_at: datetime,
) -> str:
    # The visible version keeps second-level timestamps for readability, so the
    # hash also includes high-resolution build time and media checksums.
    payload = {
        "created_at": created_at.isoformat(),
        "request": request.model_dump(mode="json"),
        "processed_assets": [
            {
                "card_key": asset.card_key,
                "asset_type": asset.asset_type,
                "asset_role": asset.asset_role,
                "asset_index": asset.asset_index,
                "bundle_relative_path": asset.bundle_relative_path,
                "sha256": asset.sha256,
                "size_bytes": asset.size_bytes,
                "is_missing": asset.is_missing,
            }
            for asset in processed_assets
        ],
    }
    encoded = json.dumps(payload, ensure_ascii=False, sort_keys=True).encode("utf-8")
    return hashlib.sha256(encoded).hexdigest()


def _write_json(path: Path, payload: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2, sort_keys=True),
        encoding="utf-8",
    )


def _sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as file:
        for chunk in iter(lambda: file.read(1024 * 1024), b""):
            digest.update(chunk)
    return digest.hexdigest()


def _is_relative_to(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
    except ValueError:
        return False
    return True
