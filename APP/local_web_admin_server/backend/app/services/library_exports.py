from __future__ import annotations

import re
from dataclasses import dataclass
from datetime import UTC, datetime
from http import HTTPStatus
from pathlib import Path
from typing import Any

from backend.app.config import ServerSettings
from backend.app.db.connection import open_connection
from backend.app.db.migrations import initialize_database
from backend.app.importers.excel_parser import EXCEL_COLUMNS
from backend.app.utils.xlsx_writer import CellValue, build_xlsx_workbook


SOURCE_METADATA_COLUMNS = (
    "source_excel_file",
    "source_sheet_name",
    "source_row_number",
)
FINAL_LIBRARY_COLUMNS = (*EXCEL_COLUMNS, *SOURCE_METADATA_COLUMNS)
IMAGE_COLUMNS = ("image1", "image2", "image3", "image4")
AUDIO_COLUMNS = ("word_audio", "example1_audio", "example2_audio")


class LibraryExportError(Exception):
    def __init__(self, status_code: int, detail: str) -> None:
        self.status_code = status_code
        self.detail = detail
        super().__init__(detail)


@dataclass(frozen=True)
class ActiveLibraryExportMetadata:
    library_id: str
    library_name: str
    version: str
    created_at: str


@dataclass(frozen=True)
class LibraryGroup:
    group_id: str
    name: str
    sort_order: int


@dataclass(frozen=True)
class FinalLibraryExcelExport:
    content: bytes
    filename: str
    library_version: str


class FinalLibraryExcelExportService:
    def __init__(self, settings: ServerSettings) -> None:
        self._settings = settings

    def export_active_library(self) -> FinalLibraryExcelExport:
        initialize_database(self._settings)
        connection = open_connection(self._settings.database_path)
        try:
            metadata = _active_library_metadata(connection)
            groups = _active_groups(connection, metadata.library_id)
            if not groups:
                raise LibraryExportError(
                    HTTPStatus.NOT_FOUND,
                    "No active library groups are available.",
                )

            media_by_card_key = _media_by_card_key(connection, metadata.library_id)
            sheets: list[tuple[str, list[list[CellValue]]]] = [
                ("ExportSummary", _summary_rows(metadata, groups))
            ]
            exported_row_count = 0
            for group in groups:
                rows = _group_rows(
                    connection=connection,
                    library_id=metadata.library_id,
                    group=group,
                    media_by_card_key=media_by_card_key,
                )
                exported_row_count += max(len(rows) - 1, 0)
                sheets.append((group.name, rows))

            sheets[0] = ("ExportSummary", _summary_rows(metadata, groups, exported_row_count))
        finally:
            connection.close()

        workbook = build_xlsx_workbook(sheets)
        return FinalLibraryExcelExport(
            content=workbook.getvalue(),
            filename=_export_filename(metadata),
            library_version=metadata.version,
        )


def _active_library_metadata(connection) -> ActiveLibraryExportMetadata:
    row = connection.execute(
        """
        SELECT
            libraries.id AS library_id,
            libraries.name AS library_name,
            library_versions.version,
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
    if row is None:
        raise LibraryExportError(HTTPStatus.NOT_FOUND, "No active library version")
    return ActiveLibraryExportMetadata(
        library_id=row["library_id"],
        library_name=row["library_name"],
        version=row["version"],
        created_at=row["created_at"],
    )


def _active_groups(connection, library_id: str) -> list[LibraryGroup]:
    rows = connection.execute(
        """
        SELECT id, name, sort_order
        FROM mobile_groups
        WHERE library_id = ?
        ORDER BY sort_order, name, id
        """,
        (library_id,),
    ).fetchall()
    return [
        LibraryGroup(
            group_id=row["id"],
            name=row["name"],
            sort_order=int(row["sort_order"]),
        )
        for row in rows
    ]


def _media_by_card_key(connection, library_id: str) -> dict[str, dict[str, str]]:
    rows = connection.execute(
        """
        SELECT
            media_assets.card_key,
            media_assets.asset_type,
            media_assets.asset_role,
            media_assets.asset_index,
            media_assets.original_filename
        FROM media_assets
        JOIN cards ON cards.card_key = media_assets.card_key
        WHERE cards.library_id = ?
          AND cards.is_archived = 0
        ORDER BY media_assets.card_key, media_assets.asset_role, media_assets.asset_index
        """,
        (library_id,),
    ).fetchall()
    media: dict[str, dict[str, str]] = {}
    for row in rows:
        card_media = media.setdefault(row["card_key"], {})
        if row["asset_type"] == "image":
            column = f"image{int(row['asset_index'])}"
            if column in IMAGE_COLUMNS:
                card_media[column] = row["original_filename"]
        elif row["asset_role"] in AUDIO_COLUMNS:
            card_media[row["asset_role"]] = row["original_filename"]
    return media


def _group_rows(
    *,
    connection,
    library_id: str,
    group: LibraryGroup,
    media_by_card_key: dict[str, dict[str, str]],
) -> list[list[CellValue]]:
    rows: list[list[CellValue]] = [list(FINAL_LIBRARY_COLUMNS)]
    card_rows = connection.execute(
        """
        SELECT
            cards.card_key,
            cards.french_word,
            cards.zh_translation,
            cards.en_translation,
            cards.concept_explanation,
            cards.initial_familiarity,
            cards.source_excel_file,
            cards.source_sheet_name,
            COALESCE(card_group_memberships.source_row_number, cards.source_row_number)
                AS source_row_number,
            noun_details.gender,
            noun_details.masc_singular,
            noun_details.masc_plural,
            noun_details.fem_singular,
            noun_details.fem_plural,
            example1.fr_text AS example1_fr,
            example1.zh_text AS example1_zh,
            example1.en_text AS example1_en,
            example2.fr_text AS example2_fr,
            example2.zh_text AS example2_zh,
            example2.en_text AS example2_en
        FROM card_group_memberships
        JOIN cards ON cards.card_key = card_group_memberships.card_key
        JOIN noun_details ON noun_details.card_key = cards.card_key
        LEFT JOIN examples AS example1
            ON example1.card_key = cards.card_key
           AND example1.example_index = 1
        LEFT JOIN examples AS example2
            ON example2.card_key = cards.card_key
           AND example2.example_index = 2
        WHERE card_group_memberships.mobile_group_id = ?
          AND cards.library_id = ?
          AND cards.is_archived = 0
        ORDER BY card_group_memberships.sort_order, cards.card_key
        """,
        (group.group_id, library_id),
    ).fetchall()

    for card in card_rows:
        card_media = media_by_card_key.get(card["card_key"], {})
        rows.append(_card_export_row(card, card_media))

    return rows


def _card_export_row(card: Any, media: dict[str, str]) -> list[CellValue]:
    values: dict[str, CellValue] = {
        "card_key": card["card_key"],
        "french_word": card["french_word"],
        "gender": card["gender"],
        "zh_translation": card["zh_translation"] or "",
        "en_translation": card["en_translation"] or "",
        "concept_explanation": card["concept_explanation"] or "",
        "example1_fr": card["example1_fr"] or "",
        "example1_zh": card["example1_zh"] or "",
        "example1_en": card["example1_en"] or "",
        "example2_fr": card["example2_fr"] or "",
        "example2_zh": card["example2_zh"] or "",
        "example2_en": card["example2_en"] or "",
        "image1": media.get("image1", ""),
        "image2": media.get("image2", ""),
        "image3": media.get("image3", ""),
        "image4": media.get("image4", ""),
        "word_audio": media.get("word_audio", ""),
        "example1_audio": media.get("example1_audio", ""),
        "example2_audio": media.get("example2_audio", ""),
        "masc_singular": card["masc_singular"],
        "masc_plural": card["masc_plural"],
        "fem_singular": card["fem_singular"],
        "fem_plural": card["fem_plural"],
        "initial_familiarity": int(card["initial_familiarity"]),
        "source_excel_file": card["source_excel_file"] or "",
        "source_sheet_name": card["source_sheet_name"] or "",
        "source_row_number": card["source_row_number"],
    }
    return [values[column] for column in FINAL_LIBRARY_COLUMNS]


def _summary_rows(
    metadata: ActiveLibraryExportMetadata,
    groups: list[LibraryGroup],
    exported_row_count: int = 0,
) -> list[list[CellValue]]:
    return [
        ["Field", "Value"],
        ["Export Type", "Final Library Excel"],
        ["Library ID", metadata.library_id],
        ["Library Name", metadata.library_name],
        ["Library Version", metadata.version],
        ["Library Built At", metadata.created_at],
        ["Exported At", datetime.now(UTC).replace(microsecond=0).isoformat()],
        ["Mobile Groups", len(groups)],
        ["Exported Rows", exported_row_count],
        ["Content Sheets", ", ".join(group.name for group in groups)],
        [
            "Notes",
            "Each mobile group is exported as a worksheet. User learning state is not included.",
        ],
    ]


def _export_filename(metadata: ActiveLibraryExportMetadata) -> str:
    base = f"final-library-{metadata.library_id}-{metadata.version}"
    safe = re.sub(r"[^A-Za-z0-9._-]+", "_", base).strip("._")
    return f"{safe or 'final-library'}.xlsx"
