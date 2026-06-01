from __future__ import annotations

from typing import Annotated, Literal

from pydantic import BaseModel, Field

from backend.app.schemas.identifiers import CardKey, LibraryId, MobileGroupId

NonEmptyText = Annotated[str, Field(min_length=1, max_length=256)]


class LibraryBuildMediaAsset(BaseModel):
    asset_type: Literal["image", "audio"]
    asset_role: NonEmptyText
    asset_index: Annotated[int, Field(ge=0)] = 0
    original_filename: NonEmptyText
    relative_path: Annotated[str | None, Field(max_length=512)] = None
    source_path: Annotated[str | None, Field(max_length=1024)] = None
    sha256: Annotated[str | None, Field(pattern=r"^[a-fA-F0-9]{64}$")] = None
    mime_type: Annotated[str | None, Field(max_length=128)] = None


class LibraryBuildCard(BaseModel):
    card_key: CardKey
    french_word: NonEmptyText
    gender: Literal["m", "f", "mf"]
    zh_translation: Annotated[str, Field(max_length=512)] = ""
    en_translation: Annotated[str, Field(max_length=512)] = ""
    concept_explanation: Annotated[str, Field(max_length=2000)] = ""
    example1_fr: Annotated[str, Field(max_length=1000)] = ""
    example1_zh: Annotated[str, Field(max_length=1000)] = ""
    example1_en: Annotated[str, Field(max_length=1000)] = ""
    example2_fr: Annotated[str, Field(max_length=1000)] = ""
    example2_zh: Annotated[str, Field(max_length=1000)] = ""
    example2_en: Annotated[str, Field(max_length=1000)] = ""
    masc_singular: Annotated[str, Field(max_length=256)] = "0"
    masc_plural: Annotated[str, Field(max_length=256)] = "0"
    fem_singular: Annotated[str, Field(max_length=256)] = "0"
    fem_plural: Annotated[str, Field(max_length=256)] = "0"
    initial_familiarity: Annotated[int, Field(ge=0, le=10)] = 0
    source_excel_file: Annotated[str, Field(max_length=512)] = ""
    source_sheet_name: Annotated[str, Field(max_length=256)] = ""
    source_row_number: Annotated[int | None, Field(ge=1)] = None
    media_assets: list[LibraryBuildMediaAsset] = Field(default_factory=list)


class LibraryBuildGroup(BaseModel):
    group_id: MobileGroupId
    name: NonEmptyText
    sort_order: int = 0
    card_keys: list[CardKey] = Field(default_factory=list)


class LibraryBuildRequest(BaseModel):
    library_id: LibraryId = "default"
    library_name: NonEmptyText = "Default French Library"
    validation_error_count: Annotated[int, Field(ge=0)] = 0
    validation_warning_count: Annotated[int, Field(ge=0)] = 0
    validation_info_count: Annotated[int, Field(ge=0)] = 0
    groups: list[LibraryBuildGroup] = Field(default_factory=list)
    cards: list[LibraryBuildCard] = Field(default_factory=list)


class LibraryBuildFromImportPlanRequest(BaseModel):
    import_plan_id: NonEmptyText
    library_id: LibraryId = "default"
    library_name: Annotated[str | None, Field(min_length=1, max_length=256)] = None


class LibraryBuildWarning(BaseModel):
    severity: Literal["warning"] = "warning"
    issue_type: str
    message: str
    card_key: str | None = None
    field_name: str | None = None


class LibraryManifestResponse(BaseModel):
    library_id: LibraryId
    library_name: str
    version: str
    created_at: str
    group_count: int
    card_count: int
    asset_count: int
    bundle_size_bytes: int
    bundle_sha256: str
    bundle_url: str
    format_version: str
    content_database: str


class LibraryBuildResponse(BaseModel):
    library_id: LibraryId
    version: str
    manifest: LibraryManifestResponse
    bundle_path: str
    bundle_size_bytes: int
    bundle_sha256: str
    warnings: list[LibraryBuildWarning]


class LibraryVersionResponse(BaseModel):
    has_active_library: bool
    library_id: LibraryId | None
    library_version: str
    bundle_sha256: str | None = None
