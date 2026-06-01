from __future__ import annotations

from fastapi import APIRouter, Depends, Request

from backend.app.api.dependencies import require_local_admin_request
from backend.app.config import ServerSettings
from backend.app.schemas.dashboard import ServerDashboardResponse, ServerLogsResponse
from backend.app.services.dashboard import DashboardService
from backend.app.services.discovery import DiscoveryStatus


router = APIRouter(
    prefix="/server",
    tags=["server dashboard"],
    dependencies=[Depends(require_local_admin_request)],
)


@router.get("/dashboard", response_model=ServerDashboardResponse)
def server_dashboard(request: Request) -> ServerDashboardResponse:
    settings = _settings(request)
    return DashboardService(settings).status(_discovery_status(request, settings))


@router.get("/logs", response_model=ServerLogsResponse)
def server_logs(request: Request) -> ServerLogsResponse:
    return DashboardService(_settings(request)).logs()


def _settings(request: Request) -> ServerSettings:
    return request.app.state.settings


def _discovery_status(request: Request, settings: ServerSettings) -> DiscoveryStatus:
    status = getattr(request.app.state, "discovery_status", None)
    if isinstance(status, DiscoveryStatus):
        return status
    return DiscoveryStatus(
        enabled=settings.mdns_enabled,
        status="not_started" if settings.mdns_enabled else "disabled",
        service_type=settings.mdns_service_type,
        service_name=f"{settings.mdns_service_instance}.{settings.mdns_service_type}",
    )
