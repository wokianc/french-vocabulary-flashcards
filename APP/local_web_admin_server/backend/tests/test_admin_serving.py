from __future__ import annotations

from fastapi.testclient import TestClient

from backend.app.config import (
    API_BASE_PATH,
    APP_NAME,
    APP_VERSION,
    MDNS_SERVICE_INSTANCE,
    MDNS_SERVICE_TYPE,
    ServerSettings,
)
from backend.app.main import create_app


def _settings(tmp_path, frontend_dist_dir):
    data_dir = tmp_path / "data"
    return ServerSettings(
        app_name=APP_NAME,
        version=APP_VERSION,
        host="127.0.0.1",
        port=19010,
        data_dir=data_dir,
        database_path=data_dir / "server.sqlite",
        frontend_dist_dir=frontend_dist_dir,
        installer_log_dir=tmp_path / "logs",
        api_base_path=API_BASE_PATH,
        mdns_enabled=False,
        mdns_service_type=MDNS_SERVICE_TYPE,
        mdns_service_instance=MDNS_SERVICE_INSTANCE,
        cors_allowed_origins=("http://localhost:5173",),
        cors_rejected_origins=(),
    )


def test_admin_root_reports_missing_frontend_build(monkeypatch, tmp_path):
    settings = _settings(tmp_path, tmp_path / "missing-dist")
    monkeypatch.setattr("backend.app.main.get_settings", lambda: settings)

    with TestClient(create_app()) as client:
        response = client.get("/")

    assert response.status_code == 200
    payload = response.json()
    assert payload["status"] == "ok"
    assert payload["health_url"] == "/api/health"
    assert "Frontend build not found" in payload["message"]


def test_admin_serves_built_index_and_static_assets(monkeypatch, tmp_path):
    dist_dir = tmp_path / "dist"
    assets_dir = dist_dir / "assets"
    assets_dir.mkdir(parents=True)
    (dist_dir / "index.html").write_text(
        '<!doctype html><div id="root"></div><script src="/assets/app.js"></script>',
        encoding="utf-8",
    )
    (assets_dir / "app.js").write_text("window.__adminLoaded = true;", encoding="utf-8")

    settings = _settings(tmp_path, dist_dir)
    monkeypatch.setattr("backend.app.main.get_settings", lambda: settings)

    with TestClient(create_app()) as client:
        index_response = client.get("/")
        asset_response = client.get("/assets/app.js")
        nested_route_response = client.get("/settings")

    assert index_response.status_code == 200
    assert 'id="root"' in index_response.text
    assert asset_response.status_code == 200
    assert "window.__adminLoaded" in asset_response.text
    assert nested_route_response.status_code == 200
    assert 'id="root"' in nested_route_response.text
