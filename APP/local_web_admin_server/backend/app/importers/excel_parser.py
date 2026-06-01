from __future__ import annotations

from collections.abc import Iterable
from dataclasses import dataclass, field
from pathlib import Path
from typing import Literal
from zipfile import BadZipFile

from openpyxl import load_workbook
from openpyxl.utils.exceptions import InvalidFileException


Severity = Literal["error", "warning", "info"]

EXCEL_COLUMNS = (
    "card_key",
    "french_word",
    "gender",
    "zh_translation",
    "en_translation",
    "concept_explanation",
    "example1_fr",
    "example1_zh",
    "example1_en",
    "example2_fr",
    "example2_zh",
    "example2_en",
    "image1",
    "image2",
    "image3",
    "image4",
    "word_audio",
    "example1_audio",
    "example2_audio",
    "masc_singular",
    "masc_plural",
    "fem_singular",
    "fem_plural",
    "initial_familiarity",
)

OPTIONAL_COLUMNS = ("initial_familiarity",)
REQUIRED_SCHEMA_COLUMNS = tuple(
    column for column in EXCEL_COLUMNS if column not in OPTIONAL_COLUMNS
)
REQUIRED_VALUE_COLUMNS = ("card_key", "french_word", "gender")
AUDIO_COLUMNS = ("word_audio", "example1_audio", "example2_audio")
VALID_GENDERS = {"m", "f", "mf"}


@dataclass(frozen=True)
class ValidationIssue:
    severity: Severity
    issue_type: str
    message: str
    excel_file: str
    sheet_name: str
    row_number: int | None = None
    card_key: str | None = None
    field_name: str | None = None
    suggested_fix: str | None = None


@dataclass(frozen=True)
class ParsedCard:
    card_key: str
    french_word: str
    gender: str
    initial_familiarity: int
    values: dict[str, str]
    source_excel_file: str
    source_sheet_name: str
    source_row_number: int


@dataclass(frozen=True)
class ParsedSheet:
    source_excel_file: str
    sheet_name: str
    row_count: int
    cards: list[ParsedCard] = field(default_factory=list)


@dataclass(frozen=True)
class ParsedWorkbook:
    file_name: str
    path: Path
    sheets: list[ParsedSheet] = field(default_factory=list)
    issues: list[ValidationIssue] = field(default_factory=list)

    @property
    def has_errors(self) -> bool:
        return any(issue.severity == "error" for issue in self.issues)


def parse_excel_workbooks(workbook_paths: Iterable[Path | str]) -> list[ParsedWorkbook]:
    return [parse_excel_workbook(workbook_path) for workbook_path in workbook_paths]


def parse_excel_workbook(workbook_path: Path | str) -> ParsedWorkbook:
    path = Path(workbook_path)
    sheets: list[ParsedSheet] = []
    issues: list[ValidationIssue] = []

    try:
        workbook = load_workbook(path, read_only=True, data_only=True)
    except (BadZipFile, InvalidFileException, OSError, ValueError) as exc:
        return ParsedWorkbook(
            file_name=path.name,
            path=path,
            sheets=[],
            issues=[
                ValidationIssue(
                    severity="error",
                    issue_type="workbook_read_error",
                    message=f"Workbook could not be parsed: {exc}",
                    excel_file=path.name,
                    sheet_name="",
                    suggested_fix="Use a readable .xlsx or .xlsm Excel workbook.",
                )
            ],
        )

    try:
        for worksheet in workbook.worksheets:
            parsed_sheet, sheet_issues = _parse_sheet(path.name, worksheet)
            sheets.append(parsed_sheet)
            issues.extend(sheet_issues)
    finally:
        workbook.close()

    return ParsedWorkbook(file_name=path.name, path=path, sheets=sheets, issues=issues)


def _parse_sheet(excel_file: str, worksheet) -> tuple[ParsedSheet, list[ValidationIssue]]:
    sheet_name = worksheet.title
    issues: list[ValidationIssue] = []

    header_map, header_issues = _read_header_map(excel_file, worksheet)
    issues.extend(header_issues)
    missing_columns = [
        column for column in REQUIRED_SCHEMA_COLUMNS if column not in header_map
    ]
    for column in missing_columns:
        issues.append(
            ValidationIssue(
                severity="error",
                issue_type="missing_required_column",
                message=f"Missing required column: {column}",
                excel_file=excel_file,
                sheet_name=sheet_name,
                field_name=column,
                suggested_fix=f"Add the fixed column '{column}' to the sheet header.",
            )
        )

    if any(issue.severity == "error" for issue in issues):
        return (
            ParsedSheet(
                source_excel_file=excel_file,
                sheet_name=sheet_name,
                row_count=_count_nonblank_data_rows(worksheet),
                cards=[],
            ),
            issues,
        )

    cards: list[ParsedCard] = []
    row_count = 0

    for source_row_number, raw_row in enumerate(
        worksheet.iter_rows(min_row=2, values_only=True),
        start=2,
    ):
        row_values = _row_to_values(raw_row, header_map)
        if _is_blank_row(row_values):
            continue

        row_count += 1
        row_issues = _validate_row(
            row_values=row_values,
            excel_file=excel_file,
            sheet_name=sheet_name,
            source_row_number=source_row_number,
        )
        issues.extend(row_issues)

        if any(issue.severity == "error" for issue in row_issues):
            continue

        issues.extend(
            _audio_warnings(
                row_values=row_values,
                excel_file=excel_file,
                sheet_name=sheet_name,
                source_row_number=source_row_number,
            )
        )
        initial_familiarity = _parse_initial_familiarity(
            row_values["initial_familiarity"]
        )
        if initial_familiarity is None:
            continue

        cards.append(
            ParsedCard(
                card_key=row_values["card_key"],
                french_word=row_values["french_word"],
                gender=row_values["gender"],
                initial_familiarity=initial_familiarity,
                values=row_values,
                source_excel_file=excel_file,
                source_sheet_name=sheet_name,
                source_row_number=source_row_number,
            )
        )

    return (
        ParsedSheet(
            source_excel_file=excel_file,
            sheet_name=sheet_name,
            row_count=row_count,
            cards=cards,
        ),
        issues,
    )


def _read_header_map(
    excel_file: str,
    worksheet,
) -> tuple[dict[str, int], list[ValidationIssue]]:
    rows = worksheet.iter_rows(min_row=1, max_row=1, values_only=True)
    sheet_name = worksheet.title
    try:
        header_row = next(rows)
    except StopIteration:
        return {}, []

    header_map: dict[str, int] = {}
    issues: list[ValidationIssue] = []
    for index, value in enumerate(header_row):
        header = _cell_to_text(value)
        if not header:
            continue
        if header in header_map:
            issues.append(
                ValidationIssue(
                    severity="error",
                    issue_type="duplicate_column",
                    message=f"Duplicate column in fixed schema: {header}",
                    excel_file=excel_file,
                    sheet_name=sheet_name,
                    field_name=header,
                    suggested_fix=f"Keep exactly one '{header}' column.",
                )
            )
            continue
        header_map[header] = index

        if header not in EXCEL_COLUMNS:
            issues.append(
                ValidationIssue(
                    severity="error",
                    issue_type="unexpected_column",
                    message=f"Unexpected column outside fixed schema: {header}",
                    excel_file=excel_file,
                    sheet_name=sheet_name,
                    field_name=header,
                    suggested_fix="Remove the column or rename it to one of the fixed schema columns.",
                )
            )

    return header_map, issues


def _row_to_values(raw_row: tuple[object, ...], header_map: dict[str, int]) -> dict[str, str]:
    row_values: dict[str, str] = {}
    for column in EXCEL_COLUMNS:
        index = header_map.get(column)
        if index is None or index >= len(raw_row):
            row_values[column] = ""
        else:
            row_values[column] = _cell_to_text(raw_row[index])
    return row_values


def _count_nonblank_data_rows(worksheet) -> int:
    return sum(
        1
        for raw_row in worksheet.iter_rows(min_row=2, values_only=True)
        if any(_cell_to_text(value) for value in raw_row)
    )


def _validate_row(
    *,
    row_values: dict[str, str],
    excel_file: str,
    sheet_name: str,
    source_row_number: int,
) -> list[ValidationIssue]:
    issues: list[ValidationIssue] = []
    card_key = row_values["card_key"] or None

    for column in REQUIRED_VALUE_COLUMNS:
        if row_values[column] == "":
            issues.append(
                ValidationIssue(
                    severity="error",
                    issue_type="empty_required_value",
                    message=f"Required value is empty: {column}",
                    excel_file=excel_file,
                    sheet_name=sheet_name,
                    row_number=source_row_number,
                    card_key=card_key,
                    field_name=column,
                    suggested_fix=f"Fill '{column}' for this row.",
                )
            )

    if row_values["card_key"] and not row_values["card_key"].endswith("_fr"):
        issues.append(
            ValidationIssue(
                severity="error",
                issue_type="invalid_card_key",
                message="card_key must be stable and end with '_fr'.",
                excel_file=excel_file,
                sheet_name=sheet_name,
                row_number=source_row_number,
                card_key=row_values["card_key"],
                field_name="card_key",
                suggested_fix="Use a stable French card_key such as 'chat_fr'.",
            )
        )

    gender = row_values["gender"]
    if gender and gender not in VALID_GENDERS:
        issues.append(
            ValidationIssue(
                severity="error",
                issue_type="invalid_gender",
                message="gender must be one of: m, f, mf.",
                excel_file=excel_file,
                sheet_name=sheet_name,
                row_number=source_row_number,
                card_key=card_key,
                field_name="gender",
                suggested_fix="Set gender to 'm', 'f', or 'mf'.",
            )
        )

    familiarity_text = row_values["initial_familiarity"]
    if familiarity_text and _parse_initial_familiarity(familiarity_text) is None:
        issues.append(
            ValidationIssue(
                severity="error",
                issue_type="invalid_initial_familiarity",
                message="initial_familiarity must be an integer from 0 to 10.",
                excel_file=excel_file,
                sheet_name=sheet_name,
                row_number=source_row_number,
                card_key=card_key,
                field_name="initial_familiarity",
                suggested_fix="Use a whole number between 0 and 10, or leave it empty.",
            )
        )

    return issues


def _audio_warnings(
    *,
    row_values: dict[str, str],
    excel_file: str,
    sheet_name: str,
    source_row_number: int,
) -> list[ValidationIssue]:
    warnings: list[ValidationIssue] = []
    for column in AUDIO_COLUMNS:
        if row_values[column] == "":
            warnings.append(
                ValidationIssue(
                    severity="warning",
                    issue_type="missing_audio_warning",
                    message=f"Audio field is empty: {column}",
                    excel_file=excel_file,
                    sheet_name=sheet_name,
                    row_number=source_row_number,
                    card_key=row_values["card_key"],
                    field_name=column,
                    suggested_fix="Provide an audio filename if this card should have audio.",
                )
            )
    return warnings


def _parse_initial_familiarity(value: str) -> int | None:
    if value == "":
        return 0
    if not value.isdecimal():
        return None
    parsed = int(value)
    if 0 <= parsed <= 10:
        return parsed
    return None


def _is_blank_row(row_values: dict[str, str]) -> bool:
    return all(value == "" for value in row_values.values())


def _cell_to_text(value: object) -> str:
    if value is None:
        return ""
    if isinstance(value, float) and value.is_integer():
        return str(int(value))
    return str(value).strip()
