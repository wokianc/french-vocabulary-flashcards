from __future__ import annotations

from datetime import UTC, datetime

from fastapi import APIRouter, Request
from pydantic import BaseModel

from backend.app.config import ServerSettings
from backend.app.repositories.admin_repository import AdminRepository
from backend.app.security.network_boundary import SECURITY_HEADER_NAMES
from backend.app.schemas.dashboard import RuntimeLimitsInfo
from backend.app.services.discovery import DiscoveryStatus
from backend.app.services.future_capabilities import server_capabilities
from backend.app.services.library_build import get_active_library_version
from backend.app.services.network import build_lan_url, build_manual_connection_url
from backend.app.services.runtime_limits import runtime_limits_from_settings


router = APIRouter()


class MdnsInfo(BaseModel):
    enabled: bool
    status: str
    service_type: str
    service_name: str
    lan_ip: str | None = None
    error: str | None = None


class SecurityBoundaryInfo(BaseModel):
    network_scope: str
    admin_access: str
    mobile_api_access: str
    public_internet: str
    cors_allowed_origins: list[str]
    cors_rejected_origins: list[str]
    security_headers: list[str]
    warnings: list[str]


class HealthResponse(BaseModel):
    status: str
    server_name: str
    version: str
    library_version: str
    time: str
    data_dir: str
    api_base_path: str
    local_url: str
    lan_url: str | None
    mdns_status: str
    security_boundary: SecurityBoundaryInfo
    runtime_limits: RuntimeLimitsInfo


class ServerInfoResponse(BaseModel):
    server_name: str
    version: str
    host: str
    port: int
    api_base_path: str
    local_url: str
    lan_url: str | None
    manual_connection_url: str
    bind_warning: str | None
    mdns: MdnsInfo
    allow_mobile_registration: bool
    security_boundary: SecurityBoundaryInfo
    runtime_limits: RuntimeLimitsInfo
    capabilities: dict


@router.get("/health", response_model=HealthResponse)
def health(request: Request) -> HealthResponse:
    settings = _settings(request)
    discovery_status = _discovery_status(request, settings)
    lan_url = build_lan_url(settings, discovery_status.lan_ip)
    return HealthResponse(
        status="ok",
        server_name=settings.app_name,
        version=settings.version,
        library_version=get_active_library_version(settings),
        time=datetime.now(UTC).isoformat(),
        data_dir=str(settings.data_dir),
        api_base_path=settings.api_base_path,
        local_url=settings.local_url,
        lan_url=lan_url,
        mdns_status=discovery_status.status,
        security_boundary=_security_boundary(settings),
        runtime_limits=runtime_limits_from_settings(settings),
    )


@router.get("/server/info", response_model=ServerInfoResponse)
def server_info(request: Request) -> ServerInfoResponse:
    settings = _settings(request)
    discovery_status = _discovery_status(request, settings)
    lan_url = build_lan_url(settings, discovery_status.lan_ip)
    return ServerInfoResponse(
        server_name=settings.app_name,
        version=settings.version,
        host=settings.host,
        port=settings.port,
        api_base_path=settings.api_base_path,
        local_url=settings.local_url,
        lan_url=lan_url,
        manual_connection_url=build_manual_connection_url(settings),
        bind_warning=settings.bind_warning,
        mdns=MdnsInfo(**discovery_status.to_dict()),
        allow_mobile_registration=AdminRepository(
            settings.database_path
        ).is_mobile_registration_allowed(),
        security_boundary=_security_boundary(settings),
        runtime_limits=runtime_limits_from_settings(settings),
        capabilities=server_capabilities(),
    )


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


def _security_boundary(settings: ServerSettings) -> SecurityBoundaryInfo:
    return SecurityBoundaryInfo(
        network_scope="local_lan_only",
        admin_access="localhost_only_until_admin_login",
        mobile_api_access="lan_allowed_with_bearer_session",
        public_internet="disabled",
        cors_allowed_origins=list(settings.cors_allowed_origins),
        cors_rejected_origins=list(settings.cors_rejected_origins),
        security_headers=list(SECURITY_HEADER_NAMES),
        warnings=list(settings.security_warnings),
    )
