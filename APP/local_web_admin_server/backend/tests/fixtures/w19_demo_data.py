from __future__ import annotations

from collections import OrderedDict
from dataclasses import dataclass
from pathlib import Path
from typing import Iterable

from openpyxl import Workbook

from backend.app.importers.excel_parser import (
    EXCEL_COLUMNS,
    ParsedCard,
    ParsedWorkbook,
    ValidationIssue,
    parse_excel_workbooks,
)
from backend.app.schemas.library_build import (
    LibraryBuildCard,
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
from backend.app.services.validation_reports import build_validation_report


IMAGE_COLUMNS = ("image1", "image2", "image3", "image4")
AUDIO_COLUMNS = ("word_audio", "example1_audio", "example2_audio")
MEDIA_FIELD_TO_TYPE = {
    **{column: "image" for column in IMAGE_COLUMNS},
    **{column: "audio" for column in AUDIO_COLUMNS},
}


@dataclass(frozen=True)
class DemoGroupPlan:
    group_id: str
    name: str
    sheet_ids: tuple[str, ...]


@dataclass(frozen=True)
class DemoImportPlan:
    plan_name: str
    groups: tuple[DemoGroupPlan, ...]


@dataclass(frozen=True)
class W19DemoDataset:
    root: Path
    excel_paths: tuple[Path, Path]
    existing_media_paths: tuple[Path, ...]
    missing_media_filenames: tuple[str, ...]
    reused_sheet_id: str
    broken_import_plan: DemoImportPlan
    fixed_import_plan: DemoImportPlan


def create_w19_demo_dataset(root: Path) -> W19DemoDataset:
    root.mkdir(parents=True, exist_ok=True)
    excel_dir = root / "demo_excel"
    excel_dir.mkdir(parents=True, exist_ok=True)

    first_excel = excel_dir / "French_Nouns_A.xlsx"
    second_excel = excel_dir / "French_Nouns_B.xlsx"
    _write_workbook(
        first_excel,
        {
            "Animals": [
                _row(
                    card_key="chat_fr",
                    french_word="chat",
                    gender="m",
                    image1="chat.jpg",
                    word_audio="chat.mp3",
                    example1_audio="missing_chat_ex1.mp3",
                    masc_singular="chat",
                    masc_plural="chats",
                    initial_familiarity=2,
                ),
                _row(
                    card_key="chienne_fr",
                    french_word="chienne",
                    gender="f",
                    image1="chienne.jpg",
                    word_audio="chienne.mp3",
                    fem_singular="chienne",
                    fem_plural="chiennes",
                    initial_familiarity=1,
                ),
            ],
            "Food": [
                _row(
                    card_key="pain_fr",
                    french_word="pain",
                    gender="m",
                    image1="missing_pain.jpg",
                    word_audio="pain.mp3",
                    masc_singular="pain",
                    masc_plural="pains",
                    initial_familiarity=0,
                ),
                _row(
                    card_key="artiste_fr",
                    french_word="artiste",
                    gender="mf",
                    image1="artiste.jpg",
                    word_audio="artiste.mp3",
                    masc_singular="artiste",
                    masc_plural="artistes",
                    fem_singular="artiste",
                    fem_plural="artistes",
                    initial_familiarity=4,
                ),
            ],
        },
    )
    _write_workbook(
        second_excel,
        {
            "Home": [
                _row(
                    card_key="maison_fr",
                    french_word="maison",
                    gender="f",
                    image1="maison.jpg",
                    word_audio="maison.mp3",
                    fem_singular="maison",
                    fem_plural="maisons",
                    initial_familiarity=3,
                ),
                _row(
                    card_key="livre_fr",
                    french_word="livre",
                    gender="m",
                    image1="livre.jpg",
                    word_audio="livre.mp3",
                    masc_singular="livre",
                    masc_plural="livres",
                    initial_familiarity=5,
                ),
            ],
            "Review": [
                _row(
                    card_key="chat_fr",
                    french_word="chat",
                    gender="m",
                    image1="review_chat.jpg",
                    word_audio="review_chat.mp3",
                    masc_singular="chat",
                    masc_plural="chats",
                    initial_familiarity=7,
                ),
                _row(
                    card_key="ami_fr",
                    french_word="ami",
                    gender="mf",
                    image1="ami.jpg",
                    word_audio="ami.mp3",
                    masc_singular="ami",
                    masc_plural="amis",
                    fem_singular="amie",
                    fem_plural="amies",
                    initial_familiarity=2,
                ),
            ],
        },
    )

    missing_media_filenames = ("missing_chat_ex1.mp3", "missing_pain.jpg")
    existing_media_paths = tuple(
        _write_referenced_media(
            root,
            excel_paths=(first_excel, second_excel),
            missing_media_filenames=missing_media_filenames,
        )
    )

    animals_sheet = _sheet_id("French_Nouns_A.xlsx", "Animals")
    food_sheet = _sheet_id("French_Nouns_A.xlsx", "Food")
    home_sheet = _sheet_id("French_Nouns_B.xlsx", "Home")
    review_sheet = _sheet_id("French_Nouns_B.xlsx", "Review")
    return W19DemoDataset(
        root=root,
        excel_paths=(first_excel, second_excel),
        existing_media_paths=existing_media_paths,
        missing_media_filenames=missing_media_filenames,
        reused_sheet_id=animals_sheet,
        broken_import_plan=DemoImportPlan(
            plan_name="W19 Demo Plan With Duplicate",
            groups=(
                DemoGroupPlan(
                    group_id="group-animals",
                    name="Animals",
                    sheet_ids=(animals_sheet, review_sheet),
                ),
                DemoGroupPlan(
                    group_id="group-review",
                    name="Review",
                    sheet_ids=(animals_sheet,),
                ),
                DemoGroupPlan(
                    group_id="group-home",
                    name="Home",
                    sheet_ids=(home_sheet,),
                ),
            ),
        ),
        fixed_import_plan=DemoImportPlan(
            plan_name="W19 Demo Plan Fixed",
            groups=(
                DemoGroupPlan(
                    group_id="group-animals",
                    name="Animals",
                    sheet_ids=(animals_sheet,),
                ),
                DemoGroupPlan(
                    group_id="group-review",
                    name="Review",
                    sheet_ids=(animals_sheet, food_sheet),
                ),
                DemoGroupPlan(
                    group_id="group-home",
                    name="Home",
                    sheet_ids=(home_sheet,),
                ),
            ),
        ),
    )


def validation_report_for_plan(
    dataset: W19DemoDataset,
    parsed_workbooks: list[ParsedWorkbook],
    import_plan: DemoImportPlan,
) -> ValidationReportResponse:
    cards_by_sheet = _cards_by_sheet(parsed_workbooks)
    selected_cards = list(_selected_cards(cards_by_sheet, import_plan))
    issues = [
        _parser_issue_to_input(issue)
        for issue in _selected_parser_issues(parsed_workbooks, selected_cards)
    ]
    issues.extend(_missing_media_issues(dataset, selected_cards))
    return build_validation_report(
        issues=issues,
        source_cards=_source_card_locations(cards_by_sheet, import_plan),
        group_memberships=_group_card_locations(cards_by_sheet, import_plan),
    )


def build_request_for_plan(
    dataset: W19DemoDataset,
    parsed_workbooks: list[ParsedWorkbook],
    import_plan: DemoImportPlan,
    validation_report: ValidationReportResponse,
) -> LibraryBuildRequest:
    cards_by_sheet = _cards_by_sheet(parsed_workbooks)
    unique_cards: OrderedDict[str, ParsedCard] = OrderedDict()
    card_sources: dict[str, tuple[str, str, int]] = {}

    for card in _selected_cards(cards_by_sheet, import_plan):
        source_identity = (
            card.source_excel_file,
            card.source_sheet_name,
            card.source_row_number,
        )
        existing_source = card_sources.get(card.card_key)
        if existing_source and existing_source != source_identity:
            raise ValueError(f"Duplicate card_key cannot be built: {card.card_key}")
        card_sources[card.card_key] = source_identity
        unique_cards.setdefault(card.card_key, card)

    return LibraryBuildRequest(
        library_id="w19-demo",
        library_name="W19 Demo French Nouns",
        validation_error_count=validation_report.summary.error_count,
        validation_warning_count=validation_report.summary.warning_count,
        validation_info_count=validation_report.summary.info_count,
        groups=[
            LibraryBuildGroup(
                group_id=group.group_id,
                name=group.name,
                sort_order=index,
                card_keys=_group_card_keys(cards_by_sheet, group),
            )
            for index, group in enumerate(import_plan.groups, start=1)
        ],
        cards=[
            _build_card(dataset, card)
            for card in unique_cards.values()
        ],
    )


def _write_workbook(path: Path, sheets: dict[str, list[dict[str, object]]]) -> None:
    workbook = Workbook()
    workbook.remove(workbook.active)
    for sheet_name, rows in sheets.items():
        worksheet = workbook.create_sheet(sheet_name)
        worksheet.append(list(EXCEL_COLUMNS))
        for row in rows:
            worksheet.append([row.get(column, "") for column in EXCEL_COLUMNS])
    workbook.save(path)


def _row(**overrides: object) -> dict[str, object]:
    row: dict[str, object] = {
        column: ""
        for column in EXCEL_COLUMNS
    }
    row.update(
        {
            "zh_translation": "zh translation",
            "en_translation": "en translation",
            "concept_explanation": "compact demo explanation",
            "example1_fr": "Demo example.",
            "example1_zh": "demo zh",
            "example1_en": "demo en",
            "masc_singular": "0",
            "masc_plural": "0",
            "fem_singular": "0",
            "fem_plural": "0",
            "initial_familiarity": 0,
        }
    )
    row.update(overrides)
    card_key = str(row["card_key"])
    audio_prefix = card_key.removesuffix("_fr")
    if row["example1_audio"] == "":
        row["example1_audio"] = f"{audio_prefix}_ex1.mp3"
    if row["example2_audio"] == "":
        row["example2_audio"] = f"{audio_prefix}_ex2.mp3"
    return row


def _write_media(root: Path, media_type: str, file_name: str) -> Path:
    media_dir = root / "media" / ("images" if media_type == "image" else "audio")
    media_dir.mkdir(parents=True, exist_ok=True)
    media_path = media_dir / file_name
    media_path.write_bytes(f"w19-demo-{media_type}-{file_name}".encode("utf-8"))
    return media_path


def _write_referenced_media(
    root: Path,
    *,
    excel_paths: tuple[Path, ...],
    missing_media_filenames: tuple[str, ...],
) -> Iterable[Path]:
    missing = set(missing_media_filenames)
    written: dict[tuple[str, str], Path] = {}
    for workbook in parse_excel_workbooks(excel_paths):
        for sheet in workbook.sheets:
            for card in sheet.cards:
                for field_name, media_type in MEDIA_FIELD_TO_TYPE.items():
                    media_filename = card.values[field_name]
                    if not media_filename or media_filename in missing:
                        continue
                    media_key = (media_type, media_filename)
                    if media_key not in written:
                        written[media_key] = _write_media(root, media_type, media_filename)
    return written.values()


def _sheet_id(excel_file: str, sheet_name: str) -> str:
    return f"{excel_file}::{sheet_name}"


def _cards_by_sheet(parsed_workbooks: list[ParsedWorkbook]) -> dict[str, list[ParsedCard]]:
    return {
        _sheet_id(workbook.file_name, sheet.sheet_name): sheet.cards
        for workbook in parsed_workbooks
        for sheet in workbook.sheets
    }


def _selected_cards(
    cards_by_sheet: dict[str, list[ParsedCard]],
    import_plan: DemoImportPlan,
) -> Iterable[ParsedCard]:
    for group in import_plan.groups:
        for sheet_id in group.sheet_ids:
            yield from cards_by_sheet[sheet_id]


def _selected_parser_issues(
    parsed_workbooks: list[ParsedWorkbook],
    selected_cards: list[ParsedCard],
) -> list[ValidationIssue]:
    selected_locations = {
        (card.source_excel_file, card.source_sheet_name, card.source_row_number)
        for card in selected_cards
    }
    selected_sheets = {
        (card.source_excel_file, card.source_sheet_name)
        for card in selected_cards
    }
    issues: list[ValidationIssue] = []
    for workbook in parsed_workbooks:
        for issue in workbook.issues:
            if issue.row_number is None:
                if (issue.excel_file, issue.sheet_name) in selected_sheets:
                    issues.append(issue)
                continue
            if (issue.excel_file, issue.sheet_name, issue.row_number) in selected_locations:
                issues.append(issue)
    return issues


def _parser_issue_to_input(issue: ValidationIssue) -> ValidationIssueInput:
    return ValidationIssueInput(
        severity=issue.severity,
        issue_type=issue.issue_type,
        message=issue.message,
        excel_file=issue.excel_file,
        sheet_name=issue.sheet_name,
        row_number=issue.row_number,
        card_key=issue.card_key,
        field_name=issue.field_name,
        suggested_fix=issue.suggested_fix,
    )


def _missing_media_issues(
    dataset: W19DemoDataset,
    selected_cards: list[ParsedCard],
) -> list[ValidationIssueInput]:
    seen: set[tuple[str, str, int, str]] = set()
    issues: list[ValidationIssueInput] = []
    for card in selected_cards:
        for field_name, media_type in MEDIA_FIELD_TO_TYPE.items():
            media_filename = card.values[field_name]
            if not media_filename:
                continue
            media_path = _media_path(dataset, media_type, media_filename)
            if media_path.is_file():
                continue
            issue_key = (
                card.source_excel_file,
                card.source_sheet_name,
                card.source_row_number,
                field_name,
            )
            if issue_key in seen:
                continue
            seen.add(issue_key)
            issues.append(
                ValidationIssueInput(
                    severity="warning",
                    issue_type=(
                        "missing_image_warning"
                        if media_type == "image"
                        else "missing_audio_warning"
                    ),
                    message=f"Referenced media file is missing: {media_filename}",
                    excel_file=card.source_excel_file,
                    sheet_name=card.source_sheet_name,
                    row_number=card.source_row_number,
                    card_key=card.card_key,
                    field_name=field_name,
                    suggested_fix="Add the exact referenced media file.",
                )
            )
    return issues


def _source_card_locations(
    cards_by_sheet: dict[str, list[ParsedCard]],
    import_plan: DemoImportPlan,
) -> list[SourceCardLocation]:
    return [
        SourceCardLocation(
            card_key=card.card_key,
            excel_file=card.source_excel_file,
            sheet_name=card.source_sheet_name,
            row_number=card.source_row_number,
        )
        for card in _selected_cards(cards_by_sheet, import_plan)
    ]


def _group_card_locations(
    cards_by_sheet: dict[str, list[ParsedCard]],
    import_plan: DemoImportPlan,
) -> list[GroupCardLocation]:
    locations: list[GroupCardLocation] = []
    for group in import_plan.groups:
        for sheet_id in group.sheet_ids:
            for card in cards_by_sheet[sheet_id]:
                locations.append(
                    GroupCardLocation(
                        group_id=group.group_id,
                        group_name=group.name,
                        card_key=card.card_key,
                        excel_file=card.source_excel_file,
                        sheet_name=card.source_sheet_name,
                        row_number=card.source_row_number,
                    )
                )
    return locations


def _group_card_keys(
    cards_by_sheet: dict[str, list[ParsedCard]],
    group: DemoGroupPlan,
) -> list[str]:
    card_keys: list[str] = []
    for sheet_id in group.sheet_ids:
        card_keys.extend(card.card_key for card in cards_by_sheet[sheet_id])
    return card_keys


def _build_card(dataset: W19DemoDataset, card: ParsedCard) -> LibraryBuildCard:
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
        source_excel_file=card.source_excel_file,
        source_sheet_name=card.source_sheet_name,
        source_row_number=card.source_row_number,
        media_assets=_build_media_assets(dataset, card),
    )


def _build_media_assets(
    dataset: W19DemoDataset,
    card: ParsedCard,
) -> list[LibraryBuildMediaAsset]:
    assets: list[LibraryBuildMediaAsset] = []
    for image_index, field_name in enumerate(IMAGE_COLUMNS, start=1):
        media_filename = card.values[field_name]
        if not media_filename:
            continue
        assets.append(
            LibraryBuildMediaAsset(
                asset_type="image",
                asset_role="image",
                asset_index=image_index,
                original_filename=Path(media_filename).name,
                relative_path=media_filename,
                source_path=_source_path_for(dataset, "image", media_filename),
                mime_type="image/jpeg",
            )
        )

    for field_name in AUDIO_COLUMNS:
        media_filename = card.values[field_name]
        if not media_filename:
            continue
        assets.append(
            LibraryBuildMediaAsset(
                asset_type="audio",
                asset_role=field_name,
                asset_index=0,
                original_filename=Path(media_filename).name,
                relative_path=media_filename,
                source_path=_source_path_for(dataset, "audio", media_filename),
                mime_type="audio/mpeg",
            )
        )
    return assets


def _source_path_for(dataset: W19DemoDataset, media_type: str, media_filename: str) -> str:
    return _media_path(dataset, media_type, media_filename).relative_to(dataset.root).as_posix()


def _media_path(dataset: W19DemoDataset, media_type: str, media_filename: str) -> Path:
    return dataset.root / "media" / ("images" if media_type == "image" else "audio") / media_filename
