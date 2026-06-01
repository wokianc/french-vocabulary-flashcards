from __future__ import annotations

from typing import Any

from pydantic import BaseModel, Field


class ImportPlanWrite(BaseModel):
    plan_name: str = Field(min_length=1, max_length=120)
    payload: dict[str, Any]


class DuplicateImportPlanRequest(BaseModel):
    plan_name: str | None = Field(default=None, min_length=1, max_length=120)


class ImportPlanJsonImportRequest(BaseModel):
    plan: dict[str, Any]
    plan_name: str | None = Field(default=None, min_length=1, max_length=120)


class ImportPlanSummaryResponse(BaseModel):
    plan_id: str
    plan_name: str
    created_at: str
    updated_at: str
    group_count: int
    source_sheet_count: int


class ImportPlanResponse(ImportPlanSummaryResponse):
    schema_version: int
    payload: dict[str, Any]


class ImportPlanListResponse(BaseModel):
    plans: list[ImportPlanSummaryResponse]
