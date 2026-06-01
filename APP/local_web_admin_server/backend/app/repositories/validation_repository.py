from __future__ import annotations

from collections import defaultdict
from datetime import UTC, datetime
from pathlib import Path

from backend.app.db.connection import open_connection, transaction
from backend.app.db.migrations import initialize_database
from backend.app.schemas.validation import (
    AvailableValidationFilters,
    DuplicateCardKeyGroup,
    SourceCardLocation,
    ValidationIssueResponse,
    ValidationReportResponse,
    ValidationStatus,
    ValidationSummary,
)


class UnknownImportPlanError(ValueError):
    def __init__(self, import_plan_id: str) -> None:
        super().__init__(f"import_plan_id does not exist: {import_plan_id}")


class ValidationRepository:
    def __init__(self, database_path: Path) -> None:
        self._database_path = database_path
        initialize_database(database_path)

    def save_report(
        self,
        report: ValidationReportResponse,
        *,
        import_plan_id: str | None,
    ) -> ValidationReportResponse:
        validation_run_id = report.validation_run_id or _new_id("validation_run")
        now = _utc_now()
        status = "failed" if report.summary.error_count else "passed"
        normalized_import_plan_id = import_plan_id.strip() if import_plan_id else None

        with transaction(self._database_path) as connection:
            if normalized_import_plan_id is not None:
                import_plan_exists = connection.execute(
                    "SELECT 1 FROM import_plans WHERE id = ?",
                    (normalized_import_plan_id,),
                ).fetchone()
                if import_plan_exists is None:
                    raise UnknownImportPlanError(normalized_import_plan_id)

            connection.execute(
                """
                INSERT INTO validation_runs (
                    id,
                    import_plan_id,
                    status,
                    error_count,
                    warning_count,
                    info_count,
                    started_at,
                    finished_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    validation_run_id,
                    normalized_import_plan_id,
                    status,
                    report.summary.error_count,
                    report.summary.warning_count,
                    report.summary.info_count,
                    now,
                    now,
                ),
            )
            for issue in report.issues:
                connection.execute(
                    """
                    INSERT INTO validation_issues (
                        id,
                        validation_run_id,
                        severity,
                        issue_type,
                        message,
                        excel_file,
                        sheet_name,
                        row_number,
                        card_key,
                        field_name,
                        suggested_fix,
                        group_id,
                        group_name,
                        created_at
                    )
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                    """,
                    (
                        issue.issue_id,
                        validation_run_id,
                        issue.severity,
                        issue.issue_type,
                        issue.message,
                        issue.excel_file,
                        issue.sheet_name,
                        issue.row_number,
                        issue.card_key,
                        issue.field_name,
                        issue.suggested_fix,
                        issue.group_id,
                        issue.group_name,
                        now,
                    ),
                )

        return report.model_copy(
            update={
                "validation_run_id": validation_run_id,
                "import_plan_id": normalized_import_plan_id,
                "status": status,
                "created_at": now,
            }
        )

    def latest_report(self) -> ValidationReportResponse | None:
        connection = open_connection(self._database_path)
        try:
            run = connection.execute(
                """
                SELECT
                    id,
                    import_plan_id,
                    status,
                    error_count,
                    warning_count,
                    info_count,
                    started_at
                FROM validation_runs
                ORDER BY started_at DESC, id DESC
                LIMIT 1
                """
            ).fetchone()
            if run is None:
                return None

            issue_rows = connection.execute(
                """
                SELECT
                    id,
                    severity,
                    issue_type,
                    message,
                    excel_file,
                    sheet_name,
                    row_number,
                    card_key,
                    field_name,
                    suggested_fix,
                    group_id,
                    group_name
                FROM validation_issues
                WHERE validation_run_id = ?
                ORDER BY
                    CASE severity
                        WHEN 'error' THEN 0
                        WHEN 'warning' THEN 1
                        ELSE 2
                    END,
                    excel_file,
                    sheet_name,
                    row_number,
                    id
                """,
                (run["id"],),
            ).fetchall()
        finally:
            connection.close()

        issues = [
            ValidationIssueResponse(
                issue_id=row["id"],
                severity=row["severity"],
                issue_type=row["issue_type"],
                message=row["message"],
                excel_file=row["excel_file"],
                sheet_name=row["sheet_name"],
                row_number=row["row_number"],
                card_key=row["card_key"],
                field_name=row["field_name"],
                suggested_fix=row["suggested_fix"],
                group_id=row["group_id"],
                group_name=row["group_name"],
            )
            for row in issue_rows
        ]
        summary = ValidationSummary(
            error_count=int(run["error_count"]),
            warning_count=int(run["warning_count"]),
            info_count=int(run["info_count"]),
            blocking_error_count=int(run["error_count"]),
            build_allowed=int(run["error_count"]) == 0 and run["status"] == "passed",
        )
        return ValidationReportResponse(
            validation_run_id=run["id"],
            import_plan_id=run["import_plan_id"],
            status=_status_from_database(run["status"]),
            summary=summary,
            issues=issues,
            duplicate_card_keys=_duplicate_groups_from_issues(issues),
            available_filters=_available_filters(issues),
            filtered_issue_count=len(issues),
            created_at=run["started_at"],
        )


def _duplicate_groups_from_issues(
    issues: list[ValidationIssueResponse],
) -> list[DuplicateCardKeyGroup]:
    grouped: dict[tuple[str, str, str | None], list[ValidationIssueResponse]] = defaultdict(list)
    for issue in issues:
        if issue.issue_type not in {"duplicate_card_key_global", "duplicate_card_key_in_group"}:
            continue
        if not issue.card_key:
            continue
        group_identity = None
        if issue.issue_type == "duplicate_card_key_in_group":
            group_identity = issue.group_id or issue.group_name or _group_name_from_message(issue)
        grouped[(issue.issue_type, issue.card_key, group_identity)].append(issue)

    duplicates: list[DuplicateCardKeyGroup] = []
    for (issue_type, card_key, group_identity), grouped_issues in grouped.items():
        group_id = grouped_issues[0].group_id if issue_type == "duplicate_card_key_in_group" else None
        group_name = grouped_issues[0].group_name if issue_type == "duplicate_card_key_in_group" else None
        if issue_type == "duplicate_card_key_in_group" and group_name is None:
            group_name = group_identity
        locations = [
            SourceCardLocation(
                card_key=card_key,
                excel_file=issue.excel_file or "",
                sheet_name=issue.sheet_name or "",
                row_number=issue.row_number or 1,
            )
            for issue in grouped_issues
        ]
        duplicates.append(
            DuplicateCardKeyGroup(
                card_key=card_key,
                issue_type=issue_type,
                group_id=group_id,
                group_name=group_name,
                locations=locations,
            )
        )
    return duplicates


def _group_name_from_message(issue: ValidationIssueResponse) -> str | None:
    prefix = "Duplicate card_key inside mobile group "
    suffix = f": {issue.card_key}"
    if not issue.message.startswith(prefix) or not issue.message.endswith(suffix):
        return None
    return issue.message[len(prefix) : -len(suffix)] or None


def _available_filters(issues: list[ValidationIssueResponse]) -> AvailableValidationFilters:
    return AvailableValidationFilters(
        severities=sorted({issue.severity for issue in issues}),
        excel_files=sorted({issue.excel_file for issue in issues if issue.excel_file}),
        sheet_names=sorted({issue.sheet_name for issue in issues if issue.sheet_name}),
    )


def _status_from_database(value: str) -> ValidationStatus:
    if value in {"pending", "running", "passed", "failed"}:
        return value
    return "failed"


def _new_id(prefix: str) -> str:
    return f"{prefix}_{datetime.now(UTC).strftime('%Y%m%d%H%M%S%f')}"


def _utc_now() -> str:
    return datetime.now(UTC).isoformat()
