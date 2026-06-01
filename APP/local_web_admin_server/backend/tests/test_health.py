from __future__ import annotations

from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app


LEAKY_RESPONSE_MARKERS = (
    "traceback",
    "server.sqlite",
    "password_hash",
    "session_token_hash",
    "e:\\",
    "c:\\",
)


def test_health_uses_configured_data_dir_and_service_urls(monkeypatch, tmp_path):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_HOST", "0.0.0.0")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_PORT", "19002")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()

    with TestClient(create_app()) as client:
        response = client.get("/api/health")

    assert response.status_code == 200
    payload = response.json()
    assert payload["status"] == "ok"
    assert payload["server_name"] == "French Vocabulary Local Server"
    assert payload["library_version"] == "not_built"
    assert payload["data_dir"] == str(tmp_path)
    assert payload["local_url"] == "http://localhost:19002"
    assert payload["api_base_path"] == "/api"
    assert payload["mdns_status"] == "disabled"
    assert payload["runtime_limits"]["max_upload_file_count"] == 50
    assert payload["runtime_limits"]["rate_limit_max_buckets"] == 10000
    assert (tmp_path / "libraries").is_dir()
    assert (tmp_path / "server.sqlite").is_file()

    get_settings.cache_clear()


def test_server_info_exposes_manual_connection_details(monkeypatch, tmp_path):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_HOST", "0.0.0.0")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_PORT", "19003")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()

    with TestClient(create_app()) as client:
        response = client.get("/api/server/info")

    assert response.status_code == 200
    payload = response.json()
    assert payload["server_name"] == "French Vocabulary Local Server"
    assert payload["api_base_path"] == "/api"
    assert payload["host"] == "0.0.0.0"
    assert payload["port"] == 19003
    assert payload["local_url"] == "http://localhost:19003"
    assert payload["manual_connection_url"].startswith("http://")
    assert payload["mdns"]["service_type"] == "_french_vocab_server._tcp.local."
    assert payload["mdns"]["status"] == "disabled"
    assert payload["allow_mobile_registration"] is True
    assert payload["runtime_limits"]["max_backup_restore_bytes"] == 1024 * 1024 * 1024
    assert payload["runtime_limits"]["rate_limit_sync_per_window"] == 600

    get_settings.cache_clear()


def test_server_info_exposes_configured_runtime_limits(monkeypatch, tmp_path):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    monkeypatch.setenv("FRENCH_VOCAB_MAX_UPLOAD_FILE_COUNT", "2")
    monkeypatch.setenv("FRENCH_VOCAB_MAX_UPLOAD_FILE_BYTES", "4096")
    monkeypatch.setenv("FRENCH_VOCAB_MAX_ZIP_ENTRIES", "11")
    monkeypatch.setenv("FRENCH_VOCAB_MAX_ZIP_UNCOMPRESSED_BYTES", "8192")
    monkeypatch.setenv("FRENCH_VOCAB_MAX_ZIP_COMPRESSION_RATIO", "12")
    monkeypatch.setenv("FRENCH_VOCAB_MAX_BACKUP_RESTORE_BYTES", "16384")
    monkeypatch.setenv("FRENCH_VOCAB_RATE_LIMIT_WINDOW_SECONDS", "7")
    monkeypatch.setenv("FRENCH_VOCAB_RATE_LIMIT_AUTH_PER_WINDOW", "3")
    monkeypatch.setenv("FRENCH_VOCAB_RATE_LIMIT_ADMIN_PER_WINDOW", "4")
    monkeypatch.setenv("FRENCH_VOCAB_RATE_LIMIT_SYNC_PER_WINDOW", "5")
    monkeypatch.setenv("FRENCH_VOCAB_RATE_LIMIT_MAX_BUCKETS", "6")
    get_settings.cache_clear()

    with TestClient(create_app()) as client:
        response = client.get("/api/server/info")

    assert response.status_code == 200
    assert response.json()["runtime_limits"] == {
        "max_upload_file_count": 2,
        "max_upload_file_bytes": 4096,
        "max_zip_entries": 11,
        "max_zip_uncompressed_bytes": 8192,
        "max_zip_compression_ratio": 12,
        "max_backup_restore_bytes": 16384,
        "rate_limit_window_seconds": 7,
        "rate_limit_auth_per_window": 3,
        "rate_limit_admin_per_window": 4,
        "rate_limit_sync_per_window": 5,
        "rate_limit_max_buckets": 6,
    }

    get_settings.cache_clear()


def test_mdns_failure_does_not_break_health(monkeypatch, tmp_path):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_PORT", "19004")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "1")
    get_settings.cache_clear()

    from backend.app.services import discovery

    monkeypatch.setattr(discovery, "Zeroconf", None)

    with TestClient(create_app()) as client:
        response = client.get("/api/health")

    assert response.status_code == 200
    payload = response.json()
    assert payload["status"] == "ok"
    assert payload["mdns_status"] == "failed"

    get_settings.cache_clear()


def test_unknown_api_routes_return_json_404(monkeypatch, tmp_path):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()

    with TestClient(create_app()) as client:
        response = client.post("/api/not-yet-implemented")

    assert response.status_code == 404
    assert response.json() == {"detail": "API endpoint not found"}

    get_settings.cache_clear()


def test_w01_p1_http_001_unknown_public_cloud_routes_return_generic_json_404(
    monkeypatch,
    tmp_path,
):
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()

    with TestClient(create_app()) as client:
        responses = [
            client.get("/api/cloud/share"),
            client.get("/api/public/share"),
            client.post("/api/payments/checkout", json={}),
            client.get("/api/open-share"),
        ]

    for response in responses:
        assert response.status_code == 404
        assert response.headers["content-type"].startswith("application/json")
        assert response.json() == {"detail": "API endpoint not found"}
        body = response.text.lower()
        for marker in LEAKY_RESPONSE_MARKERS:
            assert marker not in body

    get_settings.cache_clear()
