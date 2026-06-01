from __future__ import annotations

from dataclasses import dataclass
import hashlib
import shutil
from pathlib import Path, PurePosixPath
from uuid import uuid4
from zipfile import BadZipFile, ZipFile

from fastapi import UploadFile
from openpyxl import load_workbook
from openpyxl.utils.exceptions import InvalidFileException

from backend.app.config import (
    DEFAULT_MAX_UPLOAD_FILE_BYTES,
    DEFAULT_MAX_UPLOAD_FILE_COUNT,
    DEFAULT_MAX_ZIP_COMPRESSION_RATIO,
    DEFAULT_MAX_ZIP_ENTRIES,
    DEFAULT_MAX_ZIP_UNCOMPRESSED_BYTES,
)


EXCEL_EXTENSIONS = {".xlsx", ".xlsm"}
IMAGE_EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp"}
AUDIO_EXTENSIONS = {".mp3", ".wav", ".m4a"}
ZIP_EXTENSIONS = {".zip"}
MEDIA_COLUMN_TYPES = {
    "image1": "image",
    "image2": "image",
    "image3": "image",
    "image4": "image",
    "word_audio": "audio",
    "example1_audio": "audio",
    "example2_audio": "audio",
}


class ImportUploadError(ValueError):
    pass


@dataclass(frozen=True)
class ImportUploadLimits:
    max_file_count: int = DEFAULT_MAX_UPLOAD_FILE_COUNT
    max_file_bytes: int = DEFAULT_MAX_UPLOAD_FILE_BYTES
    max_zip_entries: int = DEFAULT_MAX_ZIP_ENTRIES
    max_zip_uncompressed_bytes: int = DEFAULT_MAX_ZIP_UNCOMPRESSED_BYTES
    max_zip_compression_ratio: int = DEFAULT_MAX_ZIP_COMPRESSION_RATIO

    @classmethod
    def from_settings(cls, settings: object) -> "ImportUploadLimits":
        return cls(
            max_file_count=int(getattr(settings, "max_upload_file_count", cls.max_file_count)),
            max_file_bytes=int(getattr(settings, "max_upload_file_bytes", cls.max_file_bytes)),
            max_zip_entries=int(getattr(settings, "max_zip_entries", cls.max_zip_entries)),
            max_zip_uncompressed_bytes=int(
                getattr(
                    settings,
                    "max_zip_uncompressed_bytes",
                    cls.max_zip_uncompressed_bytes,
                )
            ),
            max_zip_compression_ratio=int(
                getattr(
                    settings,
                    "max_zip_compression_ratio",
                    cls.max_zip_compression_ratio,
                )
            ),
        )


def save_and_parse_excel_uploads(
    files: list[UploadFile],
    data_dir: Path,
    limits: ImportUploadLimits | None = None,
) -> dict:
    limits = limits or ImportUploadLimits()
    if not files:
        raise ImportUploadError("At least one Excel file is required.")
    _validate_upload_file_count(files, limits)

    batch_id = _new_batch_id("excel")
    batch_dir = data_dir / "uploads" / "excel" / batch_id
    batch_dir.mkdir(parents=True, exist_ok=True)

    summaries: list[dict] = []
    media_references: list[dict] = []
    total_sheets = 0
    total_rows = 0

    for upload in files:
        file_name = _safe_leaf_name(upload.filename)
        if Path(file_name).suffix.lower() not in EXCEL_EXTENSIONS:
            summaries.append(
                {
                    "file_name": file_name,
                    "stored_path": None,
                    "sheets": [],
                    "error": "Unsupported Excel extension. Use .xlsx or .xlsm.",
                }
            )
            continue

        target_path = _unique_destination(batch_dir / file_name)
        _copy_upload_to_path(upload, target_path, limits.max_file_bytes)

        parsed = _parse_workbook(target_path, file_name)
        summaries.append(
            {
                "file_name": file_name,
                "stored_path": target_path.relative_to(data_dir).as_posix(),
                "sheets": parsed["sheets"],
                "error": parsed["error"],
            }
        )
        media_references.extend(parsed["media_references"])
        total_sheets += len(parsed["sheets"])
        total_rows += sum(sheet["row_count"] for sheet in parsed["sheets"])

    return {
        "upload_batch_id": batch_id,
        "files": summaries,
        "total_files": len(summaries),
        "total_sheets": total_sheets,
        "total_rows": total_rows,
        "media_references": media_references,
    }


def save_resource_uploads(
    files: list[UploadFile],
    data_dir: Path,
    expected_media_references: list[dict],
    limits: ImportUploadLimits | None = None,
) -> dict:
    limits = limits or ImportUploadLimits()
    if not files:
        raise ImportUploadError("At least one resource file or ZIP is required.")
    _validate_upload_file_count(files, limits)

    batch_id = _new_batch_id("resources")
    batch_dir = data_dir / "uploads" / "resources" / batch_id
    batch_dir.mkdir(parents=True, exist_ok=True)

    assets: list[dict] = []
    ignored_files: list[str] = []
    zip_count = 0
    stable_media_root = data_dir / "media"
    staging_media_root = batch_dir / "staged_media"
    pending_assets: list[dict] = []

    try:
        for upload in files:
            relative_upload_path = _safe_relative_path(upload.filename)
            suffix = relative_upload_path.suffix.lower()

            if suffix in ZIP_EXTENSIONS:
                zip_count += 1
                zip_target = _unique_destination(batch_dir / "zips" / relative_upload_path.name)
                _copy_upload_to_path(upload, zip_target, limits.max_file_bytes)
                extracted_assets, extracted_ignored = _extract_zip_media(
                    zip_target,
                    staging_media_root,
                    limits,
                )
                pending_assets.extend(extracted_assets)
                ignored_files.extend(extracted_ignored)
                continue

            media_type = _media_type_for_suffix(suffix)
            if media_type is None:
                ignored_files.append(relative_upload_path.as_posix())
                continue

            staged_path = _stable_media_destination(
                staging_media_root,
                media_type,
                relative_upload_path,
            )
            _copy_upload_to_path(upload, staged_path, limits.max_file_bytes)
            pending_assets.append(
                {
                    "staged_path": staged_path,
                    "relative_path": relative_upload_path,
                    "media_type": media_type,
                    "source_type": "folder",
                }
            )
    except ImportUploadError:
        shutil.rmtree(batch_dir, ignore_errors=True)
        raise

    assets = _commit_staged_media(
        pending_assets,
        stable_media_root,
        data_dir,
    )

    media_issues = build_media_reference_issues(expected_media_references, assets)

    return {
        "upload_batch_id": batch_id,
        "assets": assets,
        "ignored_files": ignored_files,
        "invalid_media_errors": media_issues["invalid_media_errors"],
        "missing_media_warnings": media_issues["missing_media_warnings"],
        "unreferenced_media_infos": media_issues["unreferenced_media_infos"],
        "image_count": sum(1 for asset in assets if asset["media_type"] == "image"),
        "audio_count": sum(1 for asset in assets if asset["media_type"] == "audio"),
        "zip_count": zip_count,
    }


def build_missing_media_warnings(expected_media_references: list[dict], assets: list[dict]) -> list[dict]:
    return build_media_reference_issues(expected_media_references, assets)[
        "missing_media_warnings"
    ]


def build_media_reference_issues(expected_media_references: list[dict], assets: list[dict]) -> dict[str, list[dict]]:
    valid_references: list[tuple[dict, str]] = []
    invalid_errors: list[dict] = []
    warnings: list[dict] = []

    for reference in expected_media_references:
        raw_media_filename = str(reference.get("media_filename", ""))
        media_filename = _normalize_reference(raw_media_filename)
        if not media_filename:
            continue

        try:
            safe_reference = _safe_relative_path(media_filename)
        except ImportUploadError:
            invalid_errors.append(_invalid_media_reference_issue(reference, media_filename))
            continue

        valid_media_filename = safe_reference.as_posix()
        valid_references.append((reference, valid_media_filename))

        if _is_media_reference_matched(valid_media_filename, assets):
            continue

        media_type = str(reference.get("media_type") or "media")
        issue_type = "missing_image_warning" if media_type == "image" else "missing_audio_warning"
        warnings.append(
            {
                "severity": "warning",
                "issue_type": issue_type,
                "message": f"Referenced {media_type} file is missing: {valid_media_filename}",
                "excel_file": reference.get("source_excel_file"),
                "sheet_name": reference.get("source_sheet_name"),
                "row_number": reference.get("source_row_number"),
                "card_key": reference.get("card_key"),
                "field_name": reference.get("field_name"),
                "media_filename": valid_media_filename,
                "suggested_fix": "Add the exact referenced media filename or update the Excel cell.",
            }
        )

    return {
        "invalid_media_errors": invalid_errors,
        "missing_media_warnings": warnings,
        "unreferenced_media_infos": _build_unreferenced_media_infos(
            valid_references,
            assets,
        ),
    }


def _parse_workbook(path: Path, file_name: str) -> dict:
    sheets: list[dict] = []
    media_references: list[dict] = []

    try:
        workbook = load_workbook(path, read_only=True, data_only=True)
    except (BadZipFile, InvalidFileException, OSError, ValueError) as exc:
        return {
            "sheets": [],
            "media_references": [],
            "error": f"Workbook could not be parsed: {exc}",
        }

    try:
        for worksheet in workbook.worksheets:
            sheet_summary = _parse_sheet(file_name, worksheet)
            sheets.append(sheet_summary["sheet"])
            media_references.extend(sheet_summary["media_references"])
    finally:
        workbook.close()

    return {
        "sheets": sheets,
        "media_references": media_references,
        "error": None,
    }


def _parse_sheet(file_name: str, worksheet) -> dict:
    headers: dict[str, int] | None = None
    row_count = 0
    card_key_references: list[dict] = []
    media_references: list[dict] = []

    for row_number, values in enumerate(worksheet.iter_rows(values_only=True), start=1):
        normalized_values = [_clean_cell(value) for value in values]
        if not any(normalized_values):
            continue

        if headers is None:
            headers = {
                value: index
                for index, value in enumerate(normalized_values)
                if value
            }
            continue

        row_count += 1
        card_key = _cell_at(normalized_values, headers.get("card_key"))
        if card_key:
            card_key_references.append(
                {
                    "card_key": card_key,
                    "source_row_number": row_number,
                }
            )

        for column_name, media_type in MEDIA_COLUMN_TYPES.items():
            column_index = headers.get(column_name)
            media_filename = _normalize_reference(_cell_at(normalized_values, column_index))
            if not media_filename:
                continue

            media_references.append(
                {
                    "media_type": media_type,
                    "media_filename": media_filename,
                    "source_excel_file": file_name,
                    "source_sheet_name": worksheet.title,
                    "source_row_number": row_number,
                    "field_name": column_name,
                    "card_key": card_key or None,
                }
            )

    return {
        "sheet": {
            "sheet_name": worksheet.title,
            "row_count": row_count,
            "media_reference_count": len(media_references),
            "card_key_references": card_key_references,
        },
        "media_references": media_references,
    }


def _extract_zip_media(
    zip_path: Path,
    staging_media_root: Path,
    limits: ImportUploadLimits,
) -> tuple[list[dict], list[str]]:
    assets: list[dict] = []
    ignored: list[str] = []

    try:
        with ZipFile(zip_path) as archive:
            entries = archive.infolist()
            _validate_zip_limits(entries, limits, zip_path.name)
            media_members: list[tuple[object, Path, str]] = []
            seen_member_paths: set[str] = set()
            for member in entries:
                if member.is_dir():
                    continue
                relative_path = _safe_relative_path(member.filename)
                normalized_member_path = relative_path.as_posix()
                if normalized_member_path in seen_member_paths:
                    raise ImportUploadError(
                        "Resource ZIP contains duplicate entry: "
                        f"{zip_path.name} has {normalized_member_path}."
                    )
                seen_member_paths.add(normalized_member_path)
                media_type = _media_type_for_suffix(relative_path.suffix.lower())
                if media_type is None:
                    ignored.append(relative_path.as_posix())
                    continue
                media_members.append((member, relative_path, media_type))

            for member, relative_path, media_type in media_members:
                target_path = _stable_media_destination(
                    staging_media_root,
                    media_type,
                    relative_path,
                )
                target_path.parent.mkdir(parents=True, exist_ok=True)
                with archive.open(member) as source, target_path.open("wb") as target:
                    shutil.copyfileobj(source, target)
                assets.append(
                    {
                        "staged_path": target_path,
                        "relative_path": relative_path,
                        "media_type": media_type,
                        "source_type": "zip",
                    }
                )
    except BadZipFile as exc:
        raise ImportUploadError(f"Resource ZIP could not be parsed: {zip_path.name}") from exc

    return assets, ignored


def _commit_staged_media(
    pending_assets: list[dict],
    stable_media_root: Path,
    data_dir: Path,
) -> list[dict]:
    assets: list[dict] = []
    for pending_asset in pending_assets:
        relative_path = pending_asset["relative_path"]
        media_type = pending_asset["media_type"]
        target_path = _stable_media_destination(stable_media_root, media_type, relative_path)
        target_path.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(pending_asset["staged_path"], target_path)
        assets.append(
            _asset_summary(
                target_path,
                data_dir,
                relative_path,
                media_type,
                pending_asset["source_type"],
            )
        )
    return assets


def _asset_summary(
    path: Path,
    data_dir: Path,
    reference_path: Path,
    media_type: str,
    source_type: str,
) -> dict:
    return {
        "file_name": path.name,
        "relative_path": reference_path.as_posix(),
        "stored_path": path.relative_to(data_dir).as_posix(),
        "media_type": media_type,
        "source_type": source_type,
        "size_bytes": path.stat().st_size,
        "sha256": _sha256_file(path),
    }


def _validate_upload_file_count(
    files: list[UploadFile],
    limits: ImportUploadLimits,
) -> None:
    if len(files) > limits.max_file_count:
        raise ImportUploadError(
            "Upload contains too many files: "
            f"{len(files)} received, maximum is {limits.max_file_count}."
        )


def _validate_zip_limits(
    entries: list[object],
    limits: ImportUploadLimits,
    archive_name: str,
) -> None:
    if len(entries) > limits.max_zip_entries:
        raise ImportUploadError(
            f"Resource ZIP contains too many entries: {archive_name} has "
            f"{len(entries)}, maximum is {limits.max_zip_entries}."
        )

    total_uncompressed_bytes = 0
    for entry in entries:
        if getattr(entry, "is_dir")():
            continue
        total_uncompressed_bytes += max(int(getattr(entry, "file_size", 0)), 0)
        compressed_bytes = max(int(getattr(entry, "compress_size", 0)), 1)
        if (
            getattr(entry, "file_size", 0) > 0
            and int(getattr(entry, "file_size", 0)) / compressed_bytes
            > limits.max_zip_compression_ratio
        ):
            raise ImportUploadError(
                "Resource ZIP entry compression ratio is too high: "
                f"{archive_name} contains {getattr(entry, 'filename', 'unknown')}."
            )
        if total_uncompressed_bytes > limits.max_zip_uncompressed_bytes:
            raise ImportUploadError(
                "Resource ZIP is too large after decompression: "
                f"{archive_name} exceeds {limits.max_zip_uncompressed_bytes} bytes."
            )


def _copy_upload_to_path(upload: UploadFile, target_path: Path, max_bytes: int) -> None:
    target_path.parent.mkdir(parents=True, exist_ok=True)
    upload.file.seek(0)
    bytes_written = 0
    with target_path.open("wb") as target:
        while True:
            chunk = upload.file.read(1024 * 1024)
            if not chunk:
                break
            bytes_written += len(chunk)
            if bytes_written > max_bytes:
                target.close()
                target_path.unlink(missing_ok=True)
                raise ImportUploadError(
                    "Uploaded file exceeds configured size limit: "
                    f"{_safe_leaf_name(upload.filename)} is larger than {max_bytes} bytes."
                )
            target.write(chunk)


def _safe_leaf_name(filename: str | None) -> str:
    if not filename:
        raise ImportUploadError("Uploaded file is missing a filename.")
    leaf_name = PurePosixPath(filename.replace("\\", "/")).name.strip()
    if not leaf_name or leaf_name in {".", ".."}:
        raise ImportUploadError("Uploaded file has an invalid filename.")
    return leaf_name


def _safe_relative_path(filename: str | None) -> Path:
    if not filename:
        raise ImportUploadError("Uploaded file is missing a filename.")
    normalized = filename.replace("\\", "/").strip()
    if normalized.startswith("/"):
        raise ImportUploadError("Uploaded file path must be relative.")
    parts: list[str] = []
    for part in PurePosixPath(normalized).parts:
        if part in {"", "."}:
            continue
        if part == "..":
            raise ImportUploadError("Uploaded file path cannot contain '..'.")
        if ":" in part:
            raise ImportUploadError("Uploaded file path cannot contain drive or stream separators.")
        parts.append(part)
    if not parts:
        raise ImportUploadError("Uploaded file has an invalid path.")
    return Path(*parts)


def _unique_destination(path: Path) -> Path:
    if not path.exists():
        return path

    stem = path.stem
    suffix = path.suffix
    parent = path.parent
    index = 2
    while True:
        candidate = parent / f"{stem}_{index}{suffix}"
        if not candidate.exists():
            return candidate
        index += 1


def _media_type_for_suffix(suffix: str) -> str | None:
    if suffix in IMAGE_EXTENSIONS:
        return "image"
    if suffix in AUDIO_EXTENSIONS:
        return "audio"
    return None


def _normalize_reference(value: str) -> str:
    return value.replace("\\", "/").strip()


def _clean_cell(value: object) -> str:
    if value is None:
        return ""
    return str(value).strip()


def _cell_at(values: list[str], index: int | None) -> str:
    if index is None or index >= len(values):
        return ""
    return values[index]


def _new_batch_id(prefix: str) -> str:
    return f"{prefix}_{uuid4().hex[:12]}"


def _stable_media_destination(media_root: Path, media_type: str, relative_path: Path) -> Path:
    type_directory = "images" if media_type == "image" else "audio"
    destination = (media_root / type_directory / relative_path).resolve()
    allowed_root = (media_root / type_directory).resolve()
    if not _is_relative_to(destination, allowed_root):
        raise ImportUploadError("Uploaded file path cannot escape the media directory.")
    return destination


def _is_media_reference_matched(media_filename: str, assets: list[dict]) -> bool:
    has_path = "/" in media_filename
    for asset in assets:
        if has_path and media_filename == asset["relative_path"]:
            return True
        if not has_path and media_filename == asset["file_name"]:
            return True
    return False


def _build_unreferenced_media_infos(
    valid_references: list[tuple[dict, str]],
    assets: list[dict],
) -> list[dict]:
    infos: list[dict] = []
    for asset in assets:
        if any(_asset_matches_reference(asset, media_filename) for _, media_filename in valid_references):
            continue

        infos.append(
            {
                "severity": "info",
                "issue_type": "unreferenced_media_info",
                "message": f"Imported media is not referenced by the current Excel selection: {asset['relative_path']}",
                "excel_file": None,
                "sheet_name": None,
                "row_number": None,
                "card_key": None,
                "field_name": None,
                "media_filename": asset["relative_path"],
                "suggested_fix": "Leave it for future rows, or remove it from the selected media resources.",
            }
        )
    return infos


def _asset_matches_reference(asset: dict, media_filename: str) -> bool:
    if "/" in media_filename:
        return media_filename == asset["relative_path"]
    return media_filename == asset["file_name"]


def _invalid_media_reference_issue(reference: dict, media_filename: str) -> dict:
    return {
        "severity": "error",
        "issue_type": "invalid_media_filename",
        "message": f"Referenced media filename is not a safe relative path: {media_filename}",
        "excel_file": reference.get("source_excel_file"),
        "sheet_name": reference.get("source_sheet_name"),
        "row_number": reference.get("source_row_number"),
        "card_key": reference.get("card_key"),
        "field_name": reference.get("field_name"),
        "media_filename": media_filename,
        "suggested_fix": "Use a filename or safe subfolder path without '..', drive letters, or absolute paths.",
    }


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
