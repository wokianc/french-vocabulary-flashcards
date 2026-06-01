from __future__ import annotations

from collections import OrderedDict
from dataclasses import dataclass
from http import HTTPStatus
from pathlib import Path, PurePosixPath
from typing import Any

from pydantic import ValidationError

from backend.app.config import ServerSettings
from backend.app.importers.excel_parser import ParsedCard, ParsedWorkbook, parse_excel_workbook
from backend.app.repositories.validation_repository import ValidationRepository
from backend.app.schemas.library_build import (
    LibraryBuildCard,
    LibraryBuildFromImportPlanRequest,
    LibraryBuildGroup,
    LibraryBuildMediaAsset,
    LibraryBuildRequest,
)
from backend.app.schemas.validation import (
    GroupCardLocation,
    SourceCardLocation,
    ValidationIssueInput,
    ValidationReportResponse,
)
from backend.app.services.import_plan_service import ImportPlanNotFoundError, ImportPlanService
from backend.app.services.library_build import LibraryBuildResult, LibraryBuildService
from backend.app.services.storage_paths import LocalStoragePaths, RuntimeDirectory, StoragePathError
from backend.app.services.validation_reports import build_validation_report


IMAGE_COLUMNS = ("image1", "image2", "image3", "image4")
AUDIO_COLUMNS = ("word_audio", "example1_audio", "example2_audio")
MEDIA_FIELD_TYPES = {
    **{column: "image" for column in IMAGE_COLUMNS},
    **{column: "audio" for column in AUDIO_COLUMNS},
}
MIME_TYPES = {
    ".jpg": "image/jpeg",
    ".jpeg": "image/jpeg",
    ".png": "image/png",
    ".webp": "image/webp",
    ".mp3": "audio/mpeg",
    ".wav": "audio/wav",
    ".m4a": "audio/mp4",
}


class LibraryBuildFromPlanError(Exception):
    def __init__(self, status_code: int, detail: str) -> None:
        self.status_code = status_code
        self.detail = detail
        super().__init__(detail)


@dataclass(frozen=True)
class SelectedSheetRef:
    excel_file_name: str
    sheet_name: str
    stored_path: str | None = None

    @property
    def file_key(self) -> str:
        return self.stored_path or self.excel_file_name


@dataclass(frozen=True)
class SelectedPlanCard:
    file_key: str
    excel_file_name: str
    card: ParsedCard


@dataclass(frozen=True)
class ImportPlanBuildContext:
    build_request: LibraryBuildRequest
    validation_report: ValidationReportResponse


def build_library_from_import_plan(
    settings: ServerSettings,
    body: LibraryBuildFromImportPlanRequest,
) -> LibraryBuildResult:
    context = build_context_from_import_plan(settings, body)
    persisted_report = ValidationRepository(settings.database_path).save_report(
        context.validation_report,
        import_plan_id=body.import_plan_id,
    )
    if persisted_report.summary.error_count > 0:
        raise LibraryBuildFromPlanError(
            HTTPStatus.CONFLICT,
            (
                "Cannot build library while validation errors remain. "
                f"Latest validation report has {persisted_report.summary.error_count} error(s)."
            ),
        )
    return LibraryBuildService(settings).build(context.build_request)


def build_request_from_import_plan(
    settings: ServerSettings,
    body: LibraryBuildFromImportPlanRequest,
) -> LibraryBuildRequest:
    return build_context_from_import_plan(settings, body).build_request


def build_context_from_import_plan(
    settings: ServerSettings,
    body: LibraryBuildFromImportPlanRequest,
) -> ImportPlanBuildContext:
    storage = LocalStoragePaths(settings.data_dir)
    plan_service = ImportPlanService(
        storage.import_plans_dir,
        database_path=settings.database_path,
    )
    try:
        import_plan = plan_service.get_plan(body.import_plan_id)
    except ImportPlanNotFoundError as exc:
        raise LibraryBuildFromPlanError(
            HTTPStatus.NOT_FOUND,
            "Import plan not found",
        ) from exc

    try:
        parsed_by_file = _parse_selected_workbooks(import_plan.payload, storage)
        cards_by_sheet = _cards_by_sheet(parsed_by_file)
        selected_cards = list(_selected_cards(import_plan.payload, cards_by_sheet))
        validation_report = _validation_report_for_plan(
            import_plan_id=import_plan.plan_id,
            payload=import_plan.payload,
            parsed_by_file=parsed_by_file,
            cards_by_sheet=cards_by_sheet,
            selected_cards=selected_cards,
            storage=storage,
        )

        return ImportPlanBuildContext(
            build_request=LibraryBuildRequest(
                library_id=body.library_id,
                library_name=body.library_name or import_plan.plan_name,
                validation_error_count=validation_report.summary.error_count,
                validation_warning_count=validation_report.summary.warning_count,
                validation_info_count=validation_report.summary.info_count,
                groups=_build_groups(import_plan.payload, cards_by_sheet),
                cards=_build_unique_cards(storage, selected_cards),
            ),
            validation_report=validation_report,
        )
    except ValidationError as exc:
        raise LibraryBuildFromPlanError(
            HTTPStatus.UNPROCESSABLE_ENTITY,
            str(exc),
        ) from exc


def _parse_selected_workbooks(
    payload: dict[str, Any],
    storage: LocalStoragePaths,
) -> dict[str, ParsedWorkbook]:
    source_files = _source_files_by_reference(payload)
    selected_refs = _selected_sheet_refs(payload)
    selected_file_refs = {
        reference.file_key: reference
        for reference in selected_refs
    }
    parsed_by_file: dict[str, ParsedWorkbook] = {}
    for file_key, reference in sorted(selected_file_refs.items()):
        path = _resolve_workbook_path(
            file_name=reference.excel_file_name,
            source_file=source_files.get(file_key) or source_files.get(reference.excel_file_name),
            storage=storage,
        )
        parsed_by_file[file_key] = parse_excel_workbook(path)
    return parsed_by_file


def _source_files_by_reference(payload: dict[str, Any]) -> dict[str, dict[str, Any]]:
    source_files: dict[str, dict[str, Any]] = {}
    duplicate_file_names: set[str] = set()
    for item in payload.get("source_excel_files", []):
        if not isinstance(item, dict) or not item.get("file_name"):
            continue
        file_name = str(item["file_name"])
        stored_path = str(item.get("stored_path", "")).strip()
        if file_name in source_files and source_files[file_name] is not item:
            duplicate_file_names.add(file_name)
        source_files[file_name] = item
        if stored_path:
            source_files[stored_path] = item

    selected_refs = _selected_sheet_refs(payload)
    for duplicate_file_name in duplicate_file_names:
        if any(ref.excel_file_name == duplicate_file_name and ref.stored_path is None for ref in selected_refs):
            raise LibraryBuildFromPlanError(
                HTTPStatus.BAD_REQUEST,
                (
                    "Import plan has duplicate source_excel_files.file_name without "
                    f"sheet-level stored_path: {duplicate_file_name}."
                ),
            )
    return source_files


def _resolve_workbook_path(
    *,
    file_name: str,
    source_file: dict[str, Any] | None,
    storage: LocalStoragePaths,
) -> Path:
    stored_path = str(source_file.get("stored_path", "")).strip() if source_file else ""
    if stored_path:
        try:
            resolved = storage.resolve_runtime_path(stored_path)
        except StoragePathError as exc:
            raise LibraryBuildFromPlanError(
                HTTPStatus.BAD_REQUEST,
                f"Source Excel stored_path is unsafe: {file_name}",
            ) from exc
        if not resolved.is_file():
            raise LibraryBuildFromPlanError(
                HTTPStatus.BAD_REQUEST,
                f"Source Excel file is missing: {file_name}",
            )
        return resolved

    safe_file_name = _safe_leaf_name(file_name)
    upload_root = storage.directory(RuntimeDirectory.UPLOADS) / "excel"
    candidates: list[Path] = []
    if upload_root.is_dir():
        for batch_dir in upload_root.iterdir():
            candidate = batch_dir / safe_file_name
            if candidate.is_file():
                candidates.append(candidate)

    if not candidates:
        raise LibraryBuildFromPlanError(
            HTTPStatus.BAD_REQUEST,
            f"Source Excel file is not available in uploads: {file_name}",
        )
    if len(candidates) > 1:
        raise LibraryBuildFromPlanError(
            HTTPStatus.BAD_REQUEST,
            (
                "Source Excel file is ambiguous across upload batches: "
                f"{file_name}. Add source_excel_files.stored_path to the import plan "
                "or re-upload and save a new plan."
            ),
        )
    return candidates[0]


def _safe_leaf_name(file_name: str) -> str:
    normalized = file_name.replace("\\", "/").strip()
    leaf_name = PurePosixPath(normalized).name
    if not leaf_name or leaf_name != normalized or ":" in leaf_name:
        raise LibraryBuildFromPlanError(
            HTTPStatus.BAD_REQUEST,
            f"Source Excel file name is unsafe: {file_name}",
        )
    return leaf_name


def _selected_sheet_refs(payload: dict[str, Any]) -> list[SelectedSheetRef]:
    refs: list[SelectedSheetRef] = []
    for group in _sorted_groups(payload):
        for sheet in _sorted_group_sheets(group):
            refs.append(_selected_sheet_ref(sheet))
    return refs


def _selected_sheet_ref(sheet: dict[str, Any]) -> SelectedSheetRef:
    return SelectedSheetRef(
        excel_file_name=str(sheet["excel_file_name"]),
        sheet_name=str(sheet["sheet_name"]),
        stored_path=str(sheet.get("stored_path", "")).strip() or None,
    )


def _cards_by_sheet(
    parsed_by_file: dict[str, ParsedWorkbook],
) -> dict[tuple[str, str], list[ParsedCard]]:
    return {
        (file_name, sheet.sheet_name): sheet.cards
        for file_name, workbook in parsed_by_file.items()
        for sheet in workbook.sheets
    }


def _selected_cards(
    payload: dict[str, Any],
    cards_by_sheet: dict[tuple[str, str], list[ParsedCard]],
) -> list[SelectedPlanCard]:
    selected: list[SelectedPlanCard] = []
    for group in _sorted_groups(payload):
        for sheet in _sorted_group_sheets(group):
            reference = _selected_sheet_ref(sheet)
            selected.extend(
                SelectedPlanCard(
                    file_key=reference.file_key,
                    excel_file_name=reference.excel_file_name,
                    card=card,
                )
                for card in cards_by_sheet.get((reference.file_key, reference.sheet_name), [])
            )
    return selected


def _validation_report_for_plan(
    *,
    import_plan_id: str,
    payload: dict[str, Any],
    parsed_by_file: dict[str, ParsedWorkbook],
    cards_by_sheet: dict[tuple[str, str], list[ParsedCard]],
    selected_cards: list[SelectedPlanCard],
    storage: LocalStoragePaths,
):
    selected_sheet_refs = _selected_sheet_refs(payload)
    issues = [
        *_missing_sheet_issues(selected_sheet_refs, cards_by_sheet),
        *_parser_issues_for_selected_sheets(selected_sheet_refs, parsed_by_file),
        *_media_reference_issues(selected_cards, storage),
    ]
    return build_validation_report(
        import_plan_id=import_plan_id,
        issues=issues,
        source_cards=[
            SourceCardLocation(
                card_key=selected.card.card_key,
                excel_file=selected.excel_file_name,
                sheet_name=selected.card.source_sheet_name,
                row_number=selected.card.source_row_number,
            )
            for selected in selected_cards
        ],
        group_memberships=_group_card_locations(payload, cards_by_sheet),
    )


def _missing_sheet_issues(
    selected_sheet_refs: list[SelectedSheetRef],
    cards_by_sheet: dict[tuple[str, str], list[ParsedCard]],
) -> list[ValidationIssueInput]:
    return [
        ValidationIssueInput(
            severity="error",
            issue_type="missing_source_sheet",
            message=(
                "Import plan references a missing sheet: "
                f"{reference.excel_file_name} / {reference.sheet_name}"
            ),
            excel_file=reference.excel_file_name,
            sheet_name=reference.sheet_name,
            suggested_fix="Upload the source workbook again or update the import plan sheet mapping.",
        )
        for reference in sorted(
            selected_sheet_refs,
            key=lambda item: (item.excel_file_name, item.sheet_name, item.file_key),
        )
        if (reference.file_key, reference.sheet_name) not in cards_by_sheet
    ]


def _parser_issues_for_selected_sheets(
    selected_sheet_refs: list[SelectedSheetRef],
    parsed_by_file: dict[str, ParsedWorkbook],
) -> list[ValidationIssueInput]:
    issues: list[ValidationIssueInput] = []
    selected_sheet_keys = {
        (reference.file_key, reference.sheet_name)
        for reference in selected_sheet_refs
    }
    selected_files = {reference.file_key for reference in selected_sheet_refs}
    display_names = {reference.file_key: reference.excel_file_name for reference in selected_sheet_refs}
    for file_key, workbook in parsed_by_file.items():
        for issue in workbook.issues:
            if issue.sheet_name:
                if (file_key, issue.sheet_name) not in selected_sheet_keys:
                    continue
            elif file_key not in selected_files:
                continue
            issues.append(
                ValidationIssueInput(
                    severity=issue.severity,
                    issue_type=issue.issue_type,
                    message=issue.message,
                    excel_file=display_names.get(file_key, file_key),
                    sheet_name=issue.sheet_name,
                    row_number=issue.row_number,
                    card_key=issue.card_key,
                    field_name=issue.field_name,
                    suggested_fix=issue.suggested_fix,
                )
            )
    return issues


def _media_reference_issues(
    selected_cards: list[SelectedPlanCard],
    storage: LocalStoragePaths,
) -> list[ValidationIssueInput]:
    issues: list[ValidationIssueInput] = []
    seen: set[tuple[str, str, int, str]] = set()

    for selected in selected_cards:
        card = selected.card
        for field_name, media_type in MEDIA_FIELD_TYPES.items():
            media_filename = card.values[field_name]
            if not media_filename:
                continue

            issue_key = (
                selected.excel_file_name,
                card.source_sheet_name,
                card.source_row_number,
                field_name,
            )
            if issue_key in seen:
                continue
            seen.add(issue_key)

            try:
                source_path = storage.resolve_runtime_path(
                    _media_source_relative_path(media_type, media_filename)
                )
            except (LibraryBuildFromPlanError, StoragePathError):
                issues.append(
                    ValidationIssueInput(
                        severity="error",
                        issue_type="invalid_media_filename",
                        message=f"Referenced media filename is not a safe relative path: {media_filename}",
                        excel_file=selected.excel_file_name,
                        sheet_name=card.source_sheet_name,
                        row_number=card.source_row_number,
                        card_key=card.card_key,
                        field_name=field_name,
                        suggested_fix="Use a filename or safe subfolder path without '..', drive letters, or absolute paths.",
                    )
                )
                continue

            if source_path.is_file():
                continue
            issues.append(
                ValidationIssueInput(
                    severity="warning",
                    issue_type=(
                        "missing_image_warning"
                        if media_type == "image"
                        else "missing_audio_warning"
                    ),
                    message=f"Referenced {media_type} file is missing: {media_filename}",
                    excel_file=selected.excel_file_name,
                    sheet_name=card.source_sheet_name,
                    row_number=card.source_row_number,
                    card_key=card.card_key,
                    field_name=field_name,
                    suggested_fix="Add the exact referenced media filename or update the Excel cell.",
                )
            )

    return issues


def _group_card_locations(
    payload: dict[str, Any],
    cards_by_sheet: dict[tuple[str, str], list[ParsedCard]],
) -> list[GroupCardLocation]:
    locations: list[GroupCardLocation] = []
    for index, group in enumerate(_sorted_groups(payload), start=1):
        group_id = _group_id(group, index)
        group_name = str(group["group_name"])
        for sheet in _sorted_group_sheets(group):
            reference = _selected_sheet_ref(sheet)
            for card in cards_by_sheet.get((reference.file_key, reference.sheet_name), []):
                locations.append(
                    GroupCardLocation(
                        group_id=group_id,
                        group_name=group_name,
                        card_key=card.card_key,
                        excel_file=reference.excel_file_name,
                        sheet_name=card.source_sheet_name,
                        row_number=card.source_row_number,
                    )
                )
    return locations


def _build_groups(
    payload: dict[str, Any],
    cards_by_sheet: dict[tuple[str, str], list[ParsedCard]],
) -> list[LibraryBuildGroup]:
    groups: list[LibraryBuildGroup] = []
    for index, group in enumerate(_sorted_groups(payload), start=1):
        card_keys: list[str] = []
        for sheet in _sorted_group_sheets(group):
            reference = _selected_sheet_ref(sheet)
            card_keys.extend(
                card.card_key
                for card in cards_by_sheet.get((reference.file_key, reference.sheet_name), [])
            )
        groups.append(
            LibraryBuildGroup(
                group_id=_group_id(group, index),
                name=str(group["group_name"]),
                sort_order=int(group["sort_order"]),
                card_keys=card_keys,
            )
        )
    return groups


def _build_unique_cards(
    storage: LocalStoragePaths,
    selected_cards: list[SelectedPlanCard],
) -> list[LibraryBuildCard]:
    unique_cards: OrderedDict[str, SelectedPlanCard] = OrderedDict()
    for selected in selected_cards:
        unique_cards.setdefault(selected.card.card_key, selected)
    return [_build_card(storage, selected) for selected in unique_cards.values()]


def _build_card(storage: LocalStoragePaths, selected: SelectedPlanCard) -> LibraryBuildCard:
    card = selected.card
    values = card.values
    return LibraryBuildCard(
        card_key=card.card_key,
        french_word=card.french_word,
        gender=card.gender,  # type: ignore[arg-type]
        zh_translation=values["zh_translation"],
        en_translation=values["en_translation"],
        concept_explanation=values["concept_explanation"],
        example1_fr=values["example1_fr"],
        example1_zh=values["example1_zh"],
        example1_en=values["example1_en"],
        example2_fr=values["example2_fr"],
        example2_zh=values["example2_zh"],
        example2_en=values["example2_en"],
        masc_singular=values["masc_singular"] or "0",
        masc_plural=values["masc_plural"] or "0",
        fem_singular=values["fem_singular"] or "0",
        fem_plural=values["fem_plural"] or "0",
        initial_familiarity=card.initial_familiarity,
        source_excel_file=selected.excel_file_name,
        source_sheet_name=card.source_sheet_name,
        source_row_number=card.source_row_number,
        media_assets=_build_media_assets(card),
    )


def _build_media_assets(
    card: ParsedCard,
) -> list[LibraryBuildMediaAsset]:
    assets: list[LibraryBuildMediaAsset] = []
    for image_index, field_name in enumerate(IMAGE_COLUMNS, start=1):
        media_filename = card.values[field_name]
        if media_filename:
            assets.append(
                _media_asset(
                    media_type="image",
                    field_name="image",
                    media_filename=media_filename,
                    asset_index=image_index,
                )
            )

    for field_name in AUDIO_COLUMNS:
        media_filename = card.values[field_name]
        if media_filename:
            assets.append(
                _media_asset(
                    media_type="audio",
                    field_name=field_name,
                    media_filename=media_filename,
                    asset_index=0,
                )
            )
    return assets


def _media_asset(
    *,
    media_type: str,
    field_name: str,
    media_filename: str,
    asset_index: int,
) -> LibraryBuildMediaAsset:
    try:
        source_path = _media_source_relative_path(media_type, media_filename)
    except LibraryBuildFromPlanError:
        source_path = None
    return LibraryBuildMediaAsset(
        asset_type=media_type,  # type: ignore[arg-type]
        asset_role=field_name,
        asset_index=asset_index,
        original_filename=PurePosixPath(media_filename.replace("\\", "/")).name,
        relative_path=media_filename,
        source_path=source_path,
        mime_type=MIME_TYPES.get(PurePosixPath(media_filename).suffix.lower()),
    )


def _media_source_relative_path(media_type: str, media_filename: str) -> str:
    type_directory = "images" if media_type == "image" else "audio"
    safe_media_filename = _safe_posix_relative_path(media_filename)
    return PurePosixPath(
        RuntimeDirectory.MEDIA.value,
        type_directory,
        safe_media_filename,
    ).as_posix()


def _safe_posix_relative_path(value: str) -> str:
    normalized = value.replace("\\", "/").strip()
    if not normalized or PurePosixPath(normalized).is_absolute() or normalized.startswith("/"):
        raise LibraryBuildFromPlanError(
            HTTPStatus.BAD_REQUEST,
            "Media relative path is unsafe.",
        )
    parts: list[str] = []
    for part in PurePosixPath(normalized).parts:
        if part in {"", "."}:
            continue
        if part == ".." or ":" in part:
            raise LibraryBuildFromPlanError(
                HTTPStatus.BAD_REQUEST,
                "Media relative path is unsafe.",
            )
        parts.append(part)
    if not parts:
        raise LibraryBuildFromPlanError(
            HTTPStatus.BAD_REQUEST,
            "Media relative path is empty.",
        )
    return PurePosixPath(*parts).as_posix()


def _sorted_groups(payload: dict[str, Any]) -> list[dict[str, Any]]:
    return sorted(
        payload.get("mobile_groups", []),
        key=lambda group: int(group.get("sort_order", 0)),
    )


def _sorted_group_sheets(group: dict[str, Any]) -> list[dict[str, Any]]:
    return sorted(
        group.get("sheets", []),
        key=lambda sheet: int(sheet.get("sheet_order", 0)),
    )


def _group_id(group: dict[str, Any], index: int) -> str:
    raw_group_id = str(group.get("group_id", "")).strip()
    return raw_group_id or f"group-{index}"
