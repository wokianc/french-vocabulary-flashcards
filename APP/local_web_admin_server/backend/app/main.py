from __future__ import annotations

from contextlib import asynccontextmanager
import logging
from pathlib import Path
from time import perf_counter

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles

from .api.admin import router as admin_router
from .api.auth import router as auth_router
from .api.backups import router as backups_router
from .api.dashboard import router as dashboard_router
from .api.health import router as health_router
from .api.import_plans import router as import_plans_router
from .api.imports import router as import_router
from .api.library import router as library_router
from .api.mobile import router as mobile_router
from .api.sync import router as sync_router
from .api.validation import router as validation_router
from .config import ensure_runtime_directories, get_settings
from .db import initialize_database
from .security.network_boundary import SecurityBoundaryMiddleware
from .security.rate_limit import RateLimitMiddleware
from .services.discovery import MdnsDiscoveryService
from .services.server_logging import configure_server_logging


logger = logging.getLogger(__name__)


def create_app() -> FastAPI:
    settings = get_settings()
    ensure_runtime_directories(settings)
    configure_server_logging(settings)

    discovery_service = MdnsDiscoveryService(settings)

    @asynccontextmanager
    async def lifespan(app_instance: FastAPI):
        initialize_database(settings)
        app_instance.state.discovery_status = discovery_service.start()
        if settings.bind_warning:
            logger.warning(settings.bind_warning)
        try:
            yield
        finally:
            app_instance.state.discovery_status = discovery_service.stop()

    app = FastAPI(
        title=settings.app_name,
        version=settings.version,
        lifespan=lifespan,
    )
    app.state.settings = settings
    app.state.discovery_status = discovery_service.status

    app.add_middleware(
        CORSMiddleware,
        allow_origins=list(settings.cors_allowed_origins),
        allow_credentials=False,
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "X-Admin-CSRF", "X-Admin-Session"],
        max_age=600,
    )

    @app.middleware("http")
    async def log_api_requests(request: Request, call_next):
        started_at = perf_counter()
        try:
            response = await call_next(request)
        except Exception:
            logger.exception("Unhandled request error %s %s", request.method, request.url.path)
            raise

        if request.url.path.startswith(settings.api_base_path):
            elapsed_ms = (perf_counter() - started_at) * 1000
            log_message = (
                "%s %s %s %.1fms",
                request.method,
                request.url.path,
                response.status_code,
                elapsed_ms,
            )
            if response.status_code >= 400:
                logger.warning(*log_message)
            else:
                logger.info(*log_message)
        return response

    app.add_middleware(RateLimitMiddleware)
    app.add_middleware(SecurityBoundaryMiddleware)

    app.include_router(admin_router, prefix=settings.api_base_path, tags=["admin"])
    app.include_router(auth_router, prefix=settings.api_base_path, tags=["auth"])
    app.include_router(backups_router, prefix=settings.api_base_path)
    app.include_router(dashboard_router, prefix=settings.api_base_path)
    app.include_router(
        auth_router,
        prefix=f"{settings.api_base_path}/mobile",
        tags=["mobile auth"],
    )
    app.include_router(health_router, prefix=settings.api_base_path, tags=["server"])
    app.include_router(
        health_router,
        prefix=f"{settings.api_base_path}/mobile",
        tags=["mobile server"],
    )
    app.include_router(import_router, prefix=settings.api_base_path, tags=["import"])
    app.include_router(import_plans_router, prefix=settings.api_base_path)
    app.include_router(library_router, prefix=settings.api_base_path, tags=["library"])
    app.include_router(mobile_router, prefix=f"{settings.api_base_path}/mobile", tags=["mobile"])
    app.include_router(sync_router, prefix=settings.api_base_path, tags=["sync"])
    app.include_router(sync_router, prefix=f"{settings.api_base_path}/mobile", tags=["mobile sync"])
    app.include_router(validation_router, prefix=settings.api_base_path)

    assets_dir = settings.frontend_dist_dir / "assets"
    if assets_dir.exists():
        app.mount("/assets", StaticFiles(directory=assets_dir), name="assets")

    @app.api_route(
        "/api/{api_path:path}",
        methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        include_in_schema=False,
    )
    def api_not_found(api_path: str):
        return JSONResponse({"detail": "API endpoint not found"}, status_code=404)

    @app.get("/{full_path:path}", include_in_schema=False, response_model=None)
    def serve_admin(full_path: str):
        dist_dir = settings.frontend_dist_dir
        requested_file = (dist_dir / full_path).resolve()

        if dist_dir.exists() and _is_relative_to(requested_file, dist_dir) and requested_file.is_file():
            return FileResponse(requested_file)

        index_file = dist_dir / "index.html"
        if index_file.exists():
            return FileResponse(index_file)

        return JSONResponse(
            {
                "status": "ok",
                "message": "Frontend build not found. Run npm.cmd run build in frontend.",
                "health_url": "/api/health",
            }
        )

    return app


def _is_relative_to(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent.resolve())
    except ValueError:
        return False
    return True


app = create_app()
