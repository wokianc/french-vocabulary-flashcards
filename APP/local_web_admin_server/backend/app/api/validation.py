from __future__ import annotations

from fastapi import APIRouter, HTTPException, Query, Request, Response

from backend.app.repositories.validation_repository import (
    UnknownImportPlanError,
    ValidationRepository,
)
from backend.app.schemas.validation import (
    Severity,
    ValidationReportRequest,
    ValidationReportResponse,
)
from backend.app.services.validation_reports import (
    build_validation_report,
    empty_validation_report,
    filter_validation_report,
    validation_report_to_csv,
)


router = APIRouter(prefix="/validation", tags=["validation"])


@router.post("/report", response_model=ValidationReportResponse)
def create_validation_report(
    request_body: ValidationReportRequest,
    request: Request,
) -> ValidationReportResponse:
    report = build_validation_report(
        issues=request_body.issues,
        source_cards=request_body.source_cards,
        group_memberships=request_body.group_memberships,
    )
    repository = _repository(request)
    try:
        return repository.save_report(report, import_plan_id=request_body.import_plan_id)
    except UnknownImportPlanError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc


@router.get("/report", response_model=ValidationReportResponse)
def get_validation_report(
    request: Request,
    severity: Severity | None = Query(default=None),
    excel_file: str | None = Query(default=None),
    sheet_name: str | None = Query(default=None),
    card_key: str | None = Query(default=None),
) -> ValidationReportResponse:
    report = _repository(request).latest_report() or empty_validation_report()
    return filter_validation_report(
        report,
        severity=severity,
        excel_file=excel_file,
        sheet_name=sheet_name,
        card_key=card_key,
    )


@router.get("/report/export")
def export_validation_report(
    request: Request,
    severity: Severity | None = Query(default=None),
    excel_file: str | None = Query(default=None),
    sheet_name: str | None = Query(default=None),
    card_key: str | None = Query(default=None),
) -> Response:
    report = get_validation_report(
        request,
        severity=severity,
        excel_file=excel_file,
        sheet_name=sheet_name,
        card_key=card_key,
    )
    csv_text = validation_report_to_csv(report)
    return Response(
        content=csv_text,
        media_type="text/csv",
        headers={"Content-Disposition": "attachment; filename=validation-report.csv"},
    )


def _repository(request: Request) -> ValidationRepository:
    return ValidationRepository(request.app.state.settings.database_path)
