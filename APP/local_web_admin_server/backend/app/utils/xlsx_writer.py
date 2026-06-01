from __future__ import annotations

from collections.abc import Sequence
from io import BytesIO
from zipfile import ZIP_DEFLATED, ZipFile
from xml.sax.saxutils import escape, quoteattr


CellValue = str | int | float | bool | None


def build_xlsx_workbook(sheets: Sequence[tuple[str, Sequence[Sequence[CellValue]]]]) -> BytesIO:
    if not sheets:
        raise ValueError("At least one worksheet is required")

    output = BytesIO()
    safe_sheets = _safe_sheets(sheets)

    with ZipFile(output, "w", compression=ZIP_DEFLATED) as archive:
        archive.writestr("[Content_Types].xml", _content_types_xml(len(safe_sheets)))
        archive.writestr("_rels/.rels", _root_rels_xml())
        archive.writestr("xl/workbook.xml", _workbook_xml([name for name, _ in safe_sheets]))
        archive.writestr("xl/_rels/workbook.xml.rels", _workbook_rels_xml(len(safe_sheets)))
        archive.writestr("xl/styles.xml", _styles_xml())

        for index, (_, rows) in enumerate(safe_sheets, 1):
            archive.writestr(f"xl/worksheets/sheet{index}.xml", _worksheet_xml(rows))

    output.seek(0)
    return output


def _safe_sheets(
    sheets: Sequence[tuple[str, Sequence[Sequence[CellValue]]]],
) -> list[tuple[str, Sequence[Sequence[CellValue]]]]:
    used_names: set[str] = set()
    safe_sheets: list[tuple[str, Sequence[Sequence[CellValue]]]] = []

    for index, (name, rows) in enumerate(sheets, 1):
        base_name = _sanitize_sheet_name(name, index)
        sheet_name = _unique_sheet_name(base_name, used_names)
        used_names.add(sheet_name.casefold())
        safe_sheets.append((sheet_name, rows))

    return safe_sheets


def _sanitize_sheet_name(name: str, index: int) -> str:
    invalid_chars = set("[]:*?/\\")
    cleaned = "".join("_" if char in invalid_chars else char for char in name).strip()
    if not cleaned:
        cleaned = f"Sheet{index}"
    return cleaned[:31]


def _unique_sheet_name(base_name: str, used_names: set[str]) -> str:
    if base_name.casefold() not in used_names:
        return base_name

    counter = 2
    while True:
        suffix = f"_{counter}"
        candidate = f"{base_name[:31 - len(suffix)]}{suffix}"
        if candidate.casefold() not in used_names:
            return candidate
        counter += 1


def _content_types_xml(sheet_count: int) -> str:
    worksheet_overrides = "\n".join(
        f'  <Override PartName="/xl/worksheets/sheet{index}.xml" '
        'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
        for index in range(1, sheet_count + 1)
    )
    return f"""<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
  <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
{worksheet_overrides}
</Types>"""


def _root_rels_xml() -> str:
    return """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>"""


def _workbook_xml(sheet_names: Sequence[str]) -> str:
    sheets_xml = "\n".join(
        f'    <sheet name={quoteattr(name)} sheetId="{index}" r:id="rId{index}"/>'
        for index, name in enumerate(sheet_names, 1)
    )
    return f"""<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets>
{sheets_xml}
  </sheets>
</workbook>"""


def _workbook_rels_xml(sheet_count: int) -> str:
    sheet_rels = "\n".join(
        f'  <Relationship Id="rId{index}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet{index}.xml"/>'
        for index in range(1, sheet_count + 1)
    )
    styles_id = sheet_count + 1
    return f"""<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
{sheet_rels}
  <Relationship Id="rId{styles_id}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
</Relationships>"""


def _styles_xml() -> str:
    return """<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <fonts count="1"><font><sz val="11"/><name val="Calibri"/></font></fonts>
  <fills count="1"><fill><patternFill patternType="none"/></fill></fills>
  <borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>
  <cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>
  <cellXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/></cellXfs>
  <cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>
  <dxfs count="0"/>
  <tableStyles count="0" defaultTableStyle="TableStyleMedium9" defaultPivotStyle="PivotStyleLight16"/>
</styleSheet>"""


def _worksheet_xml(rows: Sequence[Sequence[CellValue]]) -> str:
    row_xml = "\n".join(_row_xml(row_index, row) for row_index, row in enumerate(rows, 1))
    return f"""<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <sheetData>
{row_xml}
  </sheetData>
</worksheet>"""


def _row_xml(row_index: int, row: Sequence[CellValue]) -> str:
    cells = "".join(
        _cell_xml(row_index, column_index, value)
        for column_index, value in enumerate(row, 1)
    )
    return f'    <row r="{row_index}">{cells}</row>'


def _cell_xml(row_index: int, column_index: int, value: CellValue) -> str:
    ref = f"{_column_name(column_index)}{row_index}"
    if value is None or value == "":
        return f'<c r="{ref}"/>'
    if isinstance(value, bool):
        return f'<c r="{ref}" t="b"><v>{1 if value else 0}</v></c>'
    if isinstance(value, int | float):
        return f'<c r="{ref}"><v>{value}</v></c>'

    text = escape(str(value))
    return f'<c r="{ref}" t="inlineStr"><is><t>{text}</t></is></c>'


def _column_name(column_index: int) -> str:
    name = ""
    while column_index:
        column_index, remainder = divmod(column_index - 1, 26)
        name = chr(65 + remainder) + name
    return name
