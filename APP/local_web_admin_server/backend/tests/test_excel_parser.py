from __future__ import annotations

from pathlib import Path

from openpyxl import Workbook

from backend.app.importers.excel_parser import (
    EXCEL_COLUMNS,
    parse_excel_workbook,
    parse_excel_workbooks,
)


def _write_workbook(
    path: Path,
    rows: list[dict[str, object | None]],
    *,
    columns: tuple[str, ...] = EXCEL_COLUMNS,
    sheet_name: str = "Nouns",
) -> Path:
    workbook = Workbook()
    worksheet = workbook.active
    worksheet.title = sheet_name
    worksheet.append(list(columns))
    for row in rows:
        worksheet.append([row.get(column) for column in columns])
    workbook.save(path)
    return path


def _write_multi_sheet_workbook(
    path: Path,
    sheets: dict[str, list[dict[str, object | None]]],
) -> Path:
    workbook = Workbook()
    default_sheet = workbook.active
    workbook.remove(default_sheet)

    for sheet_name, rows in sheets.items():
        worksheet = workbook.create_sheet(sheet_name)
        worksheet.append(list(EXCEL_COLUMNS))
        for row in rows:
            worksheet.append([row.get(column) for column in EXCEL_COLUMNS])

    workbook.save(path)
    return path


def _valid_row(**overrides: object | None) -> dict[str, object | None]:
    row: dict[str, object | None] = {
        "card_key": "chat_fr",
        "french_word": "chat",
        "gender": "m",
        "zh_translation": "猫",
        "en_translation": "cat",
        "concept_explanation": "",
        "example1_fr": "",
        "example1_zh": "",
        "example1_en": "",
        "example2_fr": "",
        "example2_zh": "",
        "example2_en": "",
        "image1": "",
        "image2": "",
        "image3": "",
        "image4": "",
        "word_audio": "",
        "example1_audio": "",
        "example2_audio": "",
        "masc_singular": "chat",
        "masc_plural": "chats",
        "fem_singular": 0,
        "fem_plural": 0,
        "initial_familiarity": None,
    }
    row.update(overrides)
    return row


def test_parse_valid_workbook_returns_source_metadata_and_defaults(tmp_path):
    workbook_path = _write_workbook(
        tmp_path / "nouns.xlsx",
        [
            _valid_row(
                image1=None,
                image2=None,
                image3=None,
                image4=None,
                initial_familiarity=None,
            )
        ],
    )

    parsed = parse_excel_workbook(workbook_path)

    assert parsed.file_name == "nouns.xlsx"
    assert len(parsed.sheets) == 1
    assert parsed.has_errors is False
    assert parsed.sheets[0].row_count == 1

    card = parsed.sheets[0].cards[0]
    assert card.card_key == "chat_fr"
    assert card.initial_familiarity == 0
    assert card.source_excel_file == "nouns.xlsx"
    assert card.source_sheet_name == "Nouns"
    assert card.source_row_number == 2
    assert card.values["fem_singular"] == "0"
    assert card.values["image1"] == ""

    audio_warnings = [
        issue for issue in parsed.issues if issue.issue_type == "missing_audio_warning"
    ]
    assert {issue.field_name for issue in audio_warnings} == {
        "word_audio",
        "example1_audio",
        "example2_audio",
    }


def test_missing_required_column_is_error_but_initial_familiarity_is_optional(tmp_path):
    columns = tuple(column for column in EXCEL_COLUMNS if column != "gender")
    workbook_path = _write_workbook(
        tmp_path / "missing-column.xlsx",
        [_valid_row()],
        columns=columns,
    )

    parsed = parse_excel_workbook(workbook_path)

    assert parsed.has_errors is True
    assert parsed.sheets[0].row_count == 1
    assert parsed.sheets[0].cards == []
    assert any(
        issue.issue_type == "missing_required_column"
        and issue.field_name == "gender"
        for issue in parsed.issues
    )

    optional_columns = tuple(
        column for column in EXCEL_COLUMNS if column != "initial_familiarity"
    )
    optional_path = _write_workbook(
        tmp_path / "optional-familiarity.xlsx",
        [_valid_row()],
        columns=optional_columns,
    )

    optional_parsed = parse_excel_workbook(optional_path)

    assert optional_parsed.has_errors is False
    assert optional_parsed.sheets[0].cards[0].initial_familiarity == 0
    assert not any(
        issue.issue_type == "missing_required_column"
        and issue.field_name == "initial_familiarity"
        for issue in optional_parsed.issues
    )


def test_unexpected_and_duplicate_columns_create_schema_issues(tmp_path):
    columns_with_extra = EXCEL_COLUMNS + ("notes",)
    extra_path = _write_workbook(
        tmp_path / "extra-column.xlsx",
        [_valid_row(notes="admin note")],
        columns=columns_with_extra,
    )

    extra_parsed = parse_excel_workbook(extra_path)

    assert extra_parsed.has_errors is True
    assert extra_parsed.sheets[0].row_count == 1
    assert extra_parsed.sheets[0].cards == []
    assert any(
        issue.issue_type == "unexpected_column"
        and issue.field_name == "notes"
        for issue in extra_parsed.issues
    )

    duplicate_columns = EXCEL_COLUMNS + ("gender",)
    duplicate_path = _write_workbook(
        tmp_path / "duplicate-column.xlsx",
        [_valid_row()],
        columns=duplicate_columns,
    )

    duplicate_parsed = parse_excel_workbook(duplicate_path)

    assert duplicate_parsed.has_errors is True
    assert duplicate_parsed.sheets[0].row_count == 1
    assert duplicate_parsed.sheets[0].cards == []
    assert any(
        issue.issue_type == "duplicate_column"
        and issue.field_name == "gender"
        for issue in duplicate_parsed.issues
    )


def test_row_validation_reports_invalid_values_with_location(tmp_path):
    workbook_path = _write_workbook(
        tmp_path / "invalid-rows.xlsx",
        [
            _valid_row(
                card_key="",
                french_word="",
                gender="x",
                initial_familiarity=11,
            )
        ],
    )

    parsed = parse_excel_workbook(workbook_path)

    assert parsed.has_errors is True
    assert parsed.sheets[0].cards == []
    issue_keys = {(issue.issue_type, issue.field_name) for issue in parsed.issues}
    assert ("empty_required_value", "card_key") in issue_keys
    assert ("empty_required_value", "french_word") in issue_keys
    assert ("invalid_gender", "gender") in issue_keys
    assert ("invalid_initial_familiarity", "initial_familiarity") in issue_keys
    assert all(issue.excel_file == "invalid-rows.xlsx" for issue in parsed.issues)
    assert all(issue.sheet_name == "Nouns" for issue in parsed.issues)
    assert all(issue.row_number in {None, 2} for issue in parsed.issues)


def test_initial_familiarity_rejects_non_integer_and_negative_values(tmp_path):
    workbook_path = _write_workbook(
        tmp_path / "bad-familiarity.xlsx",
        [
            _valid_row(card_key="demi_fr", french_word="demi", initial_familiarity=5.5),
            _valid_row(card_key="moins_fr", french_word="moins", initial_familiarity=-1),
        ],
    )

    parsed = parse_excel_workbook(workbook_path)

    assert parsed.has_errors is True
    assert parsed.sheets[0].cards == []
    issues = [
        issue
        for issue in parsed.issues
        if issue.issue_type == "invalid_initial_familiarity"
    ]
    assert {issue.row_number for issue in issues} == {2, 3}
    assert {issue.card_key for issue in issues} == {"demi_fr", "moins_fr"}


def test_card_key_must_use_french_suffix(tmp_path):
    workbook_path = _write_workbook(
        tmp_path / "bad-card-key.xlsx",
        [_valid_row(card_key="chat")],
    )

    parsed = parse_excel_workbook(workbook_path)

    assert parsed.has_errors is True
    assert parsed.sheets[0].cards == []
    assert any(
        issue.issue_type == "invalid_card_key"
        and issue.field_name == "card_key"
        and issue.card_key == "chat"
        for issue in parsed.issues
    )


def test_blank_rows_are_ignored_and_valid_numeric_familiarity_is_kept(tmp_path):
    workbook_path = _write_workbook(
        tmp_path / "blank-rows.xlsx",
        [
            {column: None for column in EXCEL_COLUMNS},
            _valid_row(card_key="chien_fr", french_word="chien", initial_familiarity="10"),
        ],
    )

    parsed = parse_excel_workbook(workbook_path)

    assert parsed.has_errors is False
    assert parsed.sheets[0].row_count == 1
    assert len(parsed.sheets[0].cards) == 1
    assert parsed.sheets[0].cards[0].initial_familiarity == 10


def test_multiple_sheets_and_workbooks_keep_their_source_boundaries(tmp_path):
    first_path = _write_multi_sheet_workbook(
        tmp_path / "first.xlsx",
        {
            "Food": [_valid_row(card_key="pain_fr", french_word="pain")],
            "Animals": [_valid_row(card_key="chien_fr", french_word="chien")],
        },
    )
    second_path = _write_workbook(
        tmp_path / "second.xlsx",
        [_valid_row(card_key="maison_fr", french_word="maison")],
        sheet_name="Home",
    )

    first, second = parse_excel_workbooks([first_path, second_path])

    assert [sheet.sheet_name for sheet in first.sheets] == ["Food", "Animals"]
    assert [sheet.cards[0].source_excel_file for sheet in first.sheets] == [
        "first.xlsx",
        "first.xlsx",
    ]
    assert first.sheets[1].cards[0].source_sheet_name == "Animals"
    assert second.sheets[0].cards[0].card_key == "maison_fr"
    assert second.sheets[0].cards[0].source_sheet_name == "Home"


def test_unreadable_workbook_returns_validation_issue_without_stopping_batch(tmp_path):
    invalid_path = tmp_path / "broken.xlsx"
    invalid_path.write_text("not an excel workbook", encoding="utf-8")
    valid_path = _write_workbook(
        tmp_path / "valid.xlsx",
        [_valid_row(card_key="livre_fr", french_word="livre")],
    )

    broken, valid = parse_excel_workbooks([invalid_path, valid_path])

    assert broken.file_name == "broken.xlsx"
    assert broken.has_errors is True
    assert broken.sheets == []
    assert len(broken.issues) == 1
    assert broken.issues[0].issue_type == "workbook_read_error"
    assert broken.issues[0].excel_file == "broken.xlsx"

    assert valid.file_name == "valid.xlsx"
    assert valid.has_errors is False
    assert valid.sheets[0].cards[0].card_key == "livre_fr"
