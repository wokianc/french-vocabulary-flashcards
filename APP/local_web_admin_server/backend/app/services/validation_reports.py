from __future__ import annotations

import csv
from collections import defaultdict
from io import StringIO
from uuid import uuid4

from backend.app.schemas.validation import (
    AvailableValidationFilters,
    DuplicateCardKeyGroup,
    GroupCardLocation,
    Severity,
    SourceCardLocation,
    ValidationIssueInput,
    ValidationIssueResponse,
    ValidationReportResponse,
    ValidationStatus,
    ValidationSummary,
)


CSV_COLUMNS = (
    "severity",
    "issue_type",
    "message",
    "excel_file",
    "sheet_name",
    "row_number",
    "card_key",
    "group_id",
    "group_name",
    "field_name",
    "suggested_fix",
)


def build_validation_report(
    *,
    issues: list[ValidationIssueInput],
    source_cards: list[SourceCardLocation],
    group_memberships: list[GroupCardLocation],
    import_plan_id: str | None = None,
    validation_run_id: str | None = None,
    status: ValidationStatus | None = None,
    created_at: str | None = None,
) -> ValidationReportResponse:
    duplicate_groups = [
        *_global_duplicate_groups(source_cards),
        *_group_duplicate_groups(group_memberships),
    ]
    generated_issues = _issues_for_duplicate_groups(duplicate_groups)
    report_issues = _with_issue_ids([*issues, *generated_issues])
    summary = _summary_for(report_issues)

    resolved_status = status
    if resolved_status is None:
        resolved_status = "failed" if summary.error_count else "passed"

    return ValidationReportResponse(
        validation_run_id=validation_run_id,
        import_plan_id=import_plan_id,
        status=resolved_status,
        summary=summary,
        issues=report_issues,
        duplicate_card_keys=duplicate_groups,
        available_filters=_available_filters(report_issues),
        filtered_issue_count=len(report_issues),
        created_at=created_at,
    )


def empty_validation_report() -> ValidationReportResponse:
    return ValidationReportResponse(
        validation_run_id=None,
        import_plan_id=None,
        status="not_started",
        summary=ValidationSummary(
            error_count=0,
            warning_count=0,
            info_count=0,
            blocking_error_count=0,
            build_allowed=False,
        ),
        issues=[],
        duplicate_card_keys=[],
        available_filters=AvailableValidationFilters(
            severities=[],
            excel_files=[],
            sheet_names=[],
        ),
        filtered_issue_count=0,
        created_at=None,
    )


def filter_validation_report(
    report: ValidationReportResponse,
    *,
    severity: Severity | None = None,
    excel_file: str | None = None,
    sheet_name: str | None = None,
    card_key: str | None = None,
) -> ValidationReportResponse:
    filtered_issues = [
        issue
        for issue in report.issues
        if _matches_filters(
            issue,
            severity=severity,
            excel_file=excel_file,
            sheet_name=sheet_name,
            card_key=card_key,
        )
    ]
    visible_issue_ids = {issue.issue_id for issue in filtered_issues}
    filtered_duplicates = [
        duplicate
        for duplicate in report.duplicate_card_keys
        if (
            (card_key is None or duplicate.card_key == card_key)
            and any(
                _duplicate_location_visible(duplicate, issue)
                for issue in filtered_issues
                if issue.issue_type == duplicate.issue_type
            )
        )
    ]

    return report.model_copy(
        update={
            "issues": filtered_issues,
            "duplicate_card_keys": filtered_duplicates,
            "filtered_issue_count": len(visible_issue_ids),
        }
    )


def validation_report_to_csv(report: ValidationReportResponse) -> str:
    output = StringIO()
    writer = csv.DictWriter(output, fieldnames=CSV_COLUMNS, lineterminator="\n")
    writer.writeheader()
    for issue in report.issues:
        writer.writerow({column: getattr(issue, column) or "" for column in CSV_COLUMNS})
    return output.getvalue()


def _global_duplicate_groups(
    source_cards: list[SourceCardLocation],
) -> list[DuplicateCardKeyGroup]:
    locations_by_card_key: dict[str, list[SourceCardLocation]] = defaultdict(list)
    for location in source_cards:
        locations_by_card_key[location.card_key].append(location)

    duplicate_groups: list[DuplicateCardKeyGroup] = []
    for card_key, locations in locations_by_card_key.items():
        unique_locations = _unique_locations(locations)
        source_identity_count = len({_source_identity(location) for location in locations})
        if source_identity_count <= 1:
            continue
        duplicate_groups.append(
            DuplicateCardKeyGroup(
                card_key=card_key,
                issue_type="duplicate_card_key_global",
                locations=unique_locations,
            )
        )
    return duplicate_groups


def _group_duplicate_groups(
    group_memberships: list[GroupCardLocation],
) -> list[DuplicateCardKeyGroup]:
    locations_by_group_card_key: dict[tuple[str, str], list[GroupCardLocation]] = defaultdict(list)
    for location in group_memberships:
        locations_by_group_card_key[(location.group_id, location.card_key)].append(location)

    duplicate_groups: list[DuplicateCardKeyGroup] = []
    for (_, card_key), locations in locations_by_group_card_key.items():
        if len(locations) <= 1:
            continue
        group_id = locations[0].group_id
        group_name = locations[0].group_name
        duplicate_groups.append(
            DuplicateCardKeyGroup(
                card_key=card_key,
                issue_type="duplicate_card_key_in_group",
                group_id=group_id,
                group_name=group_name,
                locations=[
                    SourceCardLocation(
                        card_key=location.card_key,
                        excel_file=location.excel_file,
                        sheet_name=location.sheet_name,
                        row_number=location.row_number,
                    )
                    for location in locations
                ],
            )
        )
    return duplicate_groups


def _issues_for_duplicate_groups(
    duplicate_groups: list[DuplicateCardKeyGroup],
) -> list[ValidationIssueInput]:
    issues: list[ValidationIssueInput] = []
    for duplicate in duplicate_groups:
        for location in duplicate.locations:
            if duplicate.issue_type == "duplicate_card_key_in_group":
                message = (
                    f"Duplicate card_key inside mobile group "
                    f"{duplicate.group_name}: {duplicate.card_key}"
                )
                suggested_fix = (
                    "Remove one source sheet from this group or change the duplicate card_key."
                )
            else:
                message = f"Duplicate card_key across different source rows: {duplicate.card_key}"
                suggested_fix = (
                    "Keep one source row for this card_key or rename the duplicate."
                )
            issues.append(
                ValidationIssueInput(
                    severity="error",
                    issue_type=duplicate.issue_type,
                    message=message,
                    excel_file=location.excel_file,
                    sheet_name=location.sheet_name,
                    row_number=location.row_number,
                    card_key=duplicate.card_key,
                    field_name="card_key",
                    suggested_fix=suggested_fix,
                    group_id=duplicate.group_id,
                    group_name=duplicate.group_name,
                )
            )
    return issues


def _with_issue_ids(issues: list[ValidationIssueInput]) -> list[ValidationIssueResponse]:
    return [
        ValidationIssueResponse(issue_id=str(uuid4()), **issue.model_dump())
        for issue in issues
    ]


def _summary_for(issues: list[ValidationIssueResponse]) -> ValidationSummary:
    error_count = sum(1 for issue in issues if issue.severity == "error")
    warning_count = sum(1 for issue in issues if issue.severity == "warning")
    info_count = sum(1 for issue in issues if issue.severity == "info")
    return ValidationSummary(
        error_count=error_count,
        warning_count=warning_count,
        info_count=info_count,
        blocking_error_count=error_count,
        build_allowed=error_count == 0,
    )


def _available_filters(issues: list[ValidationIssueResponse]) -> AvailableValidationFilters:
    return AvailableValidationFilters(
        severities=sorted({issue.severity for issue in issues}),
        excel_files=sorted({issue.excel_file for issue in issues if issue.excel_file}),
        sheet_names=sorted({issue.sheet_name for issue in issues if issue.sheet_name}),
    )


def _matches_filters(
    issue: ValidationIssueResponse,
    *,
    severity: Severity | None,
    excel_file: str | None,
    sheet_name: str | None,
    card_key: str | None,
) -> bool:
    return (
        (severity is None or issue.severity == severity)
        and (excel_file is None or issue.excel_file == excel_file)
        and (sheet_name is None or issue.sheet_name == sheet_name)
        and (card_key is None or issue.card_key == card_key)
    )


def _duplicate_location_visible(
    duplicate: DuplicateCardKeyGroup,
    issue: ValidationIssueResponse,
) -> bool:
    if issue.card_key != duplicate.card_key:
        return False
    return any(
        issue.excel_file == location.excel_file
        and issue.sheet_name == location.sheet_name
        and issue.row_number == location.row_number
        for location in duplicate.locations
    )


def _unique_locations(locations: list[SourceCardLocation]) -> list[SourceCardLocation]:
    seen: set[tuple[str, str, int]] = set()
    unique: list[SourceCardLocation] = []
    for location in locations:
        identity = _source_identity(location)
        if identity in seen:
            continue
        seen.add(identity)
        unique.append(location)
    return unique


def _source_identity(location: SourceCardLocation) -> tuple[str, str, int]:
    return (location.excel_file, location.sheet_name, location.row_number)
