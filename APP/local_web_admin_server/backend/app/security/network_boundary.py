from __future__ import annotations

from hmac import compare_digest
from ipaddress import ip_address
import logging
from secrets import token_urlsafe
from urllib.parse import urlparse

from fastapi import Request
from fastapi.responses import JSONResponse, Response
from starlette.middleware.base import BaseHTTPMiddleware, RequestResponseEndpoint


logger = logging.getLogger(__name__)
ADMIN_LOCALHOST_ONLY_DETAIL = (
    "Admin actions are only available from localhost until "
    "admin login is implemented."
)
ADMIN_LOCAL_ORIGIN_ONLY_DETAIL = (
    "Admin state-changing requests require a same-machine Origin or Referer."
)
ADMIN_CSRF_DETAIL = "Admin write request failed CSRF validation."
ADMIN_CSRF_HEADER = "X-Admin-CSRF"
ADMIN_SESSION_HEADER = "X-Admin-Session"
UNSAFE_METHODS = {"POST", "PUT", "PATCH", "DELETE"}
SECURITY_HEADER_NAMES = (
    "Content-Security-Policy",
    "X-Content-Type-Options",
    "X-Frame-Options",
    "Referrer-Policy",
    "Permissions-Policy",
)


class SecurityBoundaryMiddleware(BaseHTTPMiddleware):
    async def dispatch(
        self,
        request: Request,
        call_next: RequestResponseEndpoint,
    ) -> Response:
        if is_admin_surface_path(request.url.path) and not is_loopback_client(
            request.client.host if request.client else ""
        ):
            response: Response = JSONResponse(
                {"detail": ADMIN_LOCALHOST_ONLY_DETAIL},
                status_code=403,
            )
            if request.url.path.startswith("/api"):
                logger.warning("%s %s %s %.1fms", request.method, request.url.path, 403, 0.0)
        elif is_admin_write_request(request) and not admin_write_request_is_trusted(request):
            response = JSONResponse(
                {"detail": ADMIN_CSRF_DETAIL},
                status_code=403,
            )
            if request.url.path.startswith("/api"):
                logger.warning("%s %s %s %.1fms", request.method, request.url.path, 403, 0.0)
        else:
            response = await call_next(request)

        apply_security_headers(response, request.url.path)
        return response


def is_loopback_client(client_host: str | None) -> bool:
    if not client_host:
        return False

    normalized = client_host.strip().strip("[]").lower()
    if normalized in {"localhost", "testclient"}:
        return True

    try:
        address = ip_address(normalized)
    except ValueError:
        return False

    if getattr(address, "ipv4_mapped", None) is not None:
        address = address.ipv4_mapped
    return address.is_loopback


def is_loopback_origin(origin_or_referer: str | None) -> bool:
    if not origin_or_referer:
        return False

    parsed = urlparse(origin_or_referer)
    if parsed.scheme not in {"http", "https"} or not parsed.hostname:
        return False
    return is_loopback_client(parsed.hostname)


def is_same_machine_admin_origin(request: Request) -> bool:
    if request.method.upper() not in UNSAFE_METHODS:
        return True

    origin = request.headers.get("origin")
    if origin is not None:
        return is_loopback_origin(origin)

    referer = request.headers.get("referer")
    if referer is not None:
        return is_loopback_origin(referer)

    return True


def is_admin_write_request(request: Request) -> bool:
    return request.method.upper() in UNSAFE_METHODS and is_admin_surface_path(request.url.path)


def admin_write_request_is_trusted(request: Request) -> bool:
    origin = request.headers.get("origin")
    referer = request.headers.get("referer")
    if not origin and not referer:
        # Local CLI/TestClient requests do not have a browser CSRF surface. The
        # localhost gate above still applies.
        return True

    source_origin = origin or _origin_from_url(referer)
    if source_origin not in _allowed_admin_origins(request) and not is_loopback_origin(
        source_origin
    ):
        return False

    token = ensure_admin_session_token(request)
    csrf_header = request.headers.get(ADMIN_CSRF_HEADER, "")
    session_header = request.headers.get(ADMIN_SESSION_HEADER, "")
    return compare_digest(csrf_header, token) and compare_digest(session_header, token)


def ensure_admin_session_token(request: Request) -> str:
    token = getattr(request.app.state, "admin_session_token", None)
    if not isinstance(token, str) or not token:
        token = token_urlsafe(32)
        request.app.state.admin_session_token = token
    return token


def _origin_from_url(value: str | None) -> str | None:
    if not value:
        return None
    parsed = urlparse(value)
    if not parsed.scheme or not parsed.netloc:
        return None
    return f"{parsed.scheme}://{parsed.netloc}"


def _allowed_admin_origins(request: Request) -> set[str]:
    host_origin = f"{request.url.scheme}://{request.headers.get('host', request.url.netloc)}"
    settings = getattr(request.app.state, "settings", None)
    configured = set(getattr(settings, "cors_allowed_origins", ())) if settings is not None else set()
    local_url = getattr(settings, "local_url", None) if settings is not None else None
    if isinstance(local_url, str) and local_url:
        configured.add(local_url)
    configured.add(host_origin)
    return configured


def is_admin_surface_path(path: str) -> bool:
    normalized_path = path.rstrip("/") or "/"

    if normalized_path in {"/", "/docs", "/redoc", "/openapi.json"}:
        return True
    if normalized_path.startswith(("/assets", "/docs/", "/redoc/")):
        return True
    if not normalized_path.startswith("/api"):
        return True
    if normalized_path.startswith(
        (
            "/api/admin",
            "/api/backups",
            "/api/import",
            "/api/import-plans",
            "/api/library",
            "/api/validation",
        )
    ):
        return True
    return normalized_path in {
        "/api/server/dashboard",
        "/api/server/logs",
    }


def apply_security_headers(response: Response, path: str) -> None:
    response.headers.setdefault(
        "Content-Security-Policy",
        "default-src 'self'; "
        "script-src 'self'; "
        "style-src 'self'; "
        "img-src 'self' data:; "
        "font-src 'self' data:; "
        "connect-src 'self'; "
        "base-uri 'self'; "
        "object-src 'none'; "
        "frame-ancestors 'none'",
    )
    response.headers.setdefault("X-Content-Type-Options", "nosniff")
    response.headers.setdefault("X-Frame-Options", "DENY")
    response.headers.setdefault("Referrer-Policy", "no-referrer")
    response.headers.setdefault(
        "Permissions-Policy",
        "camera=(), microphone=(), geolocation=(), payment=()",
    )

    if path.startswith(
        (
            "/api/auth",
            "/api/mobile/auth",
            "/api/mobile/library",
            "/api/sync",
            "/api/mobile/sync",
            "/api/admin",
            "/api/backups",
            "/api/import",
            "/api/import-plans",
            "/api/library",
            "/api/validation",
        )
    ) or path in (
        "/api/server/dashboard",
        "/api/server/logs",
    ):
        response.headers.setdefault("Cache-Control", "no-store")
