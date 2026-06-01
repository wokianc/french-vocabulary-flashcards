from __future__ import annotations

from typing import Literal

from pydantic import BaseModel, ConfigDict, Field


Severity = Literal["error", "warning", "info"]
ValidationStatus = Literal["not_started", "pending", "running", "passed", "failed"]


class ValidationIssueInput(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    severity: Severity
    issue_type: str = Field(min_length=1)
    message: str = Field(min_length=1)
    excel_file: str | None = None
    sheet_name: str | None = None
    row_number: int | None = Field(default=None, ge=1)
    card_key: str | None = None
    group_id: str | None = None
    group_name: str | None = None
    field_name: str | None = None
    suggested_fix: str | None = None


class ValidationIssueResponse(ValidationIssueInput):
    issue_id: str


class SourceCardLocation(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True)

    card_key: str = Field(min_length=1)
    excel_file: str = Field(min_length=1)
    sheet_name: str = Field(min_length=1)
    row_number: int = Field(ge=1)


class GroupCardLocation(SourceCardLocation):
    group_id: str = Field(min_length=1)
    group_name: str = Field(min_length=1)


class DuplicateCardKeyGroup(BaseModel):
    card_key: str
    issue_type: Literal["duplicate_card_key_global", "duplicate_card_key_in_group"]
    severity: Literal["error"] = "error"
    group_id: str | None = None
    group_name: str | None = None
    locations: list[SourceCardLocation]


class ValidationSummary(BaseModel):
    error_count: int = Field(ge=0)
    warning_count: int = Field(ge=0)
    info_count: int = Field(ge=0)
    blocking_error_count: int = Field(ge=0)
    build_allowed: bool


class AvailableValidationFilters(BaseModel):
    severities: list[Severity]
    excel_files: list[str]
    sheet_names: list[str]


class ValidationReportRequest(BaseModel):
    import_plan_id: str | None = None
    issues: list[ValidationIssueInput] = Field(default_factory=list)
    source_cards: list[SourceCardLocation] = Field(default_factory=list)
    group_memberships: list[GroupCardLocation] = Field(default_factory=list)


class ValidationReportResponse(BaseModel):
    validation_run_id: str | None
    import_plan_id: str | None = None
    status: ValidationStatus
    summary: ValidationSummary
    issues: list[ValidationIssueResponse]
    duplicate_card_keys: list[DuplicateCardKeyGroup]
    available_filters: AvailableValidationFilters
    filtered_issue_count: int
    created_at: str | None = None
