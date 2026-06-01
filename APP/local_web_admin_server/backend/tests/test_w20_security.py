from __future__ import annotations

import sqlite3
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app
from backend.app.security.rate_limit import (
    RateLimitMiddleware,
    RateLimitPolicy,
    SlidingWindowRateLimiter,
    _RequestWindow,
    auth_rate_limiter,
)


LEAKY_RESPONSE_MARKERS = (
    "server.sqlite",
    "traceback",
    "password_hash",
    "session_token_hash",
    "authorization",
)


@pytest.fixture(autouse=True)
def clear_settings_cache_after_test():
    yield
    get_settings.cache_clear()


def _client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch, **env: str) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    for key, value in env.items():
        monkeypatch.setenv(key, value)
    get_settings.cache_clear()
    return TestClient(create_app())


def _remote_client(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_HOST", "0.0.0.0")
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app(), client=("192.168.1.23", 54321))


def _register_payload() -> dict[str, str]:
    return {
        "username": "marie",
        "display_name": "Marie",
        "password": "Secur3Pass!",
        "device_id": "iphone-13",
        "device_name": "Marie's iPhone",
        "platform": "ios",
    }


def _assert_boundary_security_headers(response) -> None:
    assert response.headers["x-content-type-options"] == "nosniff"
    assert response.headers["x-frame-options"] == "DENY"
    assert response.headers["referrer-policy"] == "no-referrer"
    assert "frame-ancestors 'none'" in response.headers["content-security-policy"]


def _assert_json_response_does_not_leak_sensitive_context(response) -> None:
    body = response.text.lower()
    for marker in LEAKY_RESPONSE_MARKERS:
        assert marker not in body


def test_w20_security_headers_are_applied_to_api_and_admin_blocks(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    health_response = client.get("/api/health")

    assert health_response.status_code == 200
    _assert_boundary_security_headers(health_response)
    csp = health_response.headers["content-security-policy"]
    assert "'unsafe-inline'" not in csp
    assert "cdn.jsdelivr.net" not in csp

    remote_client = _remote_client(tmp_path / "remote", monkeypatch)
    blocked_response = remote_client.get("/")

    assert blocked_response.status_code == 403
    _assert_boundary_security_headers(blocked_response)
    assert blocked_response.json()["detail"] == (
        "Admin actions are only available from localhost until "
        "admin login is implemented."
    )


def test_w20_admin_write_requests_require_csrf_for_browser_origins(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    blocked = client.post(
        "/api/admin/users",
        headers={"Origin": "http://localhost:8765"},
        json={},
    )
    session = client.get("/api/admin/session").json()
    allowed = client.post(
        "/api/admin/users",
        headers={
            "Origin": "http://localhost:8765",
            "X-Admin-CSRF": session["csrf_token"],
            "X-Admin-Session": session["session_token"],
        },
        json={},
    )

    assert blocked.status_code == 403
    assert blocked.json()["detail"] == "Admin write request failed CSRF validation."
    assert allowed.status_code == 422


def test_w20_non_local_clients_can_use_mobile_api_but_not_admin_surface(tmp_path, monkeypatch):
    client = _remote_client(tmp_path, monkeypatch)

    assert client.get("/api/mobile/health").status_code == 200
    assert client.get("/api/server/info").status_code == 200

    blocked_paths = [
        "/",
        "/assets/app.js",
        "/docs",
        "/openapi.json",
        "/api/admin/users",
        "/api/backups/status",
        "/api/import/excel-files",
        "/api/import-plans",
        "/api/validation/report",
        "/api/library/build",
        "/api/library/final-library.xlsx",
        "/api/server/dashboard",
        "/api/server/logs",
    ]
    for path in blocked_paths:
        response = client.get(path) if path != "/api/library/build" else client.post(path, json={})
        assert response.status_code == 403, path
        assert response.json()["detail"] == (
            "Admin actions are only available from localhost until "
            "admin login is implemented."
        )


def test_w01_p0_sec_001_lan_clients_keep_mobile_contract_without_admin_access(
    tmp_path, monkeypatch
):
    client = _remote_client(tmp_path, monkeypatch)

    mobile_paths = [
        ("GET", "/api/mobile/health", None, 200),
        ("GET", "/api/mobile/server/info", None, 200),
        ("POST", "/api/mobile/auth/register", {}, 422),
        ("POST", "/api/mobile/auth/login", {}, 422),
        ("GET", "/api/mobile/library/version", None, 401),
        ("GET", "/api/mobile/library/manifest", None, 401),
        ("GET", "/api/mobile/library/bundle", None, 401),
        ("GET", "/api/mobile/sync/pull", None, 401),
        ("POST", "/api/mobile/sync/push", {}, 401),
    ]
    for method, path, payload, expected_status in mobile_paths:
        response = client.request(method, path, json=payload)
        assert response.status_code == expected_status, path
        assert response.status_code != 403, path
        _assert_boundary_security_headers(response)
        _assert_json_response_does_not_leak_sensitive_context(response)

    admin_response = client.get("/api/server/dashboard")
    assert admin_response.status_code == 403
    assert admin_response.json()["detail"] == (
        "Admin actions are only available from localhost until "
        "admin login is implemented."
    )
    _assert_boundary_security_headers(admin_response)
    _assert_json_response_does_not_leak_sensitive_context(admin_response)


def test_w20_cors_is_restricted_to_local_network_origins(tmp_path, monkeypatch):
    client = _client(
        tmp_path,
        monkeypatch,
        FRENCH_VOCAB_CORS_ORIGINS=(
            "*,https://example.com,http://localhost:5173,http://192.168.1.50:5173"
        ),
    )

    server_info = client.get("/api/server/info").json()
    security_boundary = server_info["security_boundary"]
    assert security_boundary["network_scope"] == "local_lan_only"
    assert security_boundary["admin_access"] == "localhost_only_until_admin_login"
    assert security_boundary["mobile_api_access"] == "lan_allowed_with_bearer_session"
    assert security_boundary["public_internet"] == "disabled"
    assert security_boundary["cors_allowed_origins"] == [
        "http://localhost:5173",
        "http://192.168.1.50:5173",
    ]
    assert security_boundary["cors_rejected_origins"] == ["*", "https://example.com"]

    allowed_preflight = client.options(
        "/api/health",
        headers={
            "Origin": "http://localhost:5173",
            "Access-Control-Request-Method": "GET",
        },
    )
    rejected_preflight = client.options(
        "/api/health",
        headers={
            "Origin": "https://example.com",
            "Access-Control-Request-Method": "GET",
        },
    )

    assert allowed_preflight.status_code == 200
    assert allowed_preflight.headers["access-control-allow-origin"] == "http://localhost:5173"
    assert allowed_preflight.headers["x-frame-options"] == "DENY"
    assert "frame-ancestors 'none'" in allowed_preflight.headers["content-security-policy"]
    assert "access-control-allow-origin" not in rejected_preflight.headers


def test_w01_p0_sec_002_origin_bank_is_reported_and_restricted(tmp_path, monkeypatch):
    client = _client(
        tmp_path,
        monkeypatch,
        FRENCH_VOCAB_CORS_ORIGINS=(
            "http://127.0.0.1:5173,"
            "http://localhost:4173,"
            "http://192.168.1.50:5173,"
            "http://[::1]:5173,"
            "HTTP://LOCALHOST:5173,"
            "http://example.com,"
            "https://example.com,"
            "*,"
            "null,"
            "http://localhost.evil.com,"
            "http://127.0.0.1.evil.com,"
            "http://192.168.1.50.evil.com,"
            "http://localhost.:5173,"
            "malformed origin"
        ),
    )

    security_boundary = client.get("/api/server/info").json()["security_boundary"]

    assert security_boundary["cors_allowed_origins"] == [
        "http://127.0.0.1:5173",
        "http://localhost:4173",
        "http://192.168.1.50:5173",
        "http://[::1]:5173",
        "HTTP://LOCALHOST:5173",
    ]
    assert security_boundary["cors_rejected_origins"] == [
        "http://example.com",
        "https://example.com",
        "*",
        "null",
        "http://localhost.evil.com",
        "http://127.0.0.1.evil.com",
        "http://192.168.1.50.evil.com",
        "http://localhost.:5173",
        "malformed origin",
    ]

    allowed_preflight = client.options(
        "/api/mobile/health",
        headers={
            "Origin": "http://[::1]:5173",
            "Access-Control-Request-Method": "GET",
        },
    )
    rejected_preflight = client.options(
        "/api/mobile/health",
        headers={
            "Origin": "http://localhost.evil.com",
            "Access-Control-Request-Method": "GET",
        },
    )

    assert allowed_preflight.status_code == 200
    assert allowed_preflight.headers["access-control-allow-origin"] == "http://[::1]:5173"
    _assert_boundary_security_headers(allowed_preflight)
    assert rejected_preflight.status_code == 400
    assert "access-control-allow-origin" not in rejected_preflight.headers
    _assert_boundary_security_headers(rejected_preflight)


def test_w01_p0_sec_003_security_headers_cover_common_error_paths(tmp_path, monkeypatch):
    local_client = _client(tmp_path, monkeypatch)
    remote_client = _remote_client(tmp_path / "remote-errors", monkeypatch)

    responses = [
        (local_client.get("/api/health"), 200),
        (local_client.get("/api/mobile/library/version"), 401),
        (remote_client.get("/"), 403),
        (local_client.get("/api/unknown-route"), 404),
        (local_client.post("/api/auth/login", json={}), 422),
    ]

    for response, expected_status in responses:
        assert response.status_code == expected_status
        _assert_boundary_security_headers(response)
        _assert_json_response_does_not_leak_sensitive_context(response)

    assert responses[3][0].json() == {"detail": "API endpoint not found"}


def test_w20_sensitive_paths_are_no_store_and_preflight_keeps_boundary_headers(
    tmp_path, monkeypatch
):
    client = _client(
        tmp_path,
        monkeypatch,
        FRENCH_VOCAB_CORS_ORIGINS="http://localhost:5173",
    )

    register_response = client.post("/api/auth/register", json=_register_payload())
    assert register_response.status_code == 201
    assert register_response.headers["cache-control"] == "no-store"
    auth_headers = {
        "Authorization": f"Bearer {register_response.json()['session_token']}"
    }

    export_response = client.get("/api/library/final-library.xlsx")
    assert export_response.status_code == 404
    assert export_response.headers["cache-control"] == "no-store"

    mobile_version_response = client.get(
        "/api/mobile/library/version",
        headers=auth_headers,
    )
    assert mobile_version_response.status_code == 200
    assert mobile_version_response.headers["cache-control"] == "no-store"

    mobile_manifest_response = client.get(
        "/api/mobile/library/manifest",
        headers=auth_headers,
    )
    assert mobile_manifest_response.status_code == 404
    assert mobile_manifest_response.headers["cache-control"] == "no-store"

    preflight_response = client.options(
        "/api/health",
        headers={
            "Origin": "http://localhost:5173",
            "Access-Control-Request-Method": "GET",
        },
    )

    assert preflight_response.status_code == 200
    assert preflight_response.headers["access-control-allow-origin"] == "http://localhost:5173"
    assert preflight_response.headers["x-frame-options"] == "DENY"
    assert "frame-ancestors 'none'" in preflight_response.headers["content-security-policy"]


def test_w20_admin_mutations_reject_cross_site_browser_origins(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)
    session_payload = client.get("/api/admin/session").json()
    admin_headers = {
        "Origin": "https://example.com",
        "X-Admin-CSRF": session_payload["csrf_token"],
        "X-Admin-Session": session_payload["session_token"],
    }

    response = client.post(
        "/api/admin/users",
        headers=admin_headers,
        json={
            "username": "marie",
            "display_name": "Marie",
            "password": "Secur3Pass!",
        },
    )

    assert response.status_code == 403
    assert response.json()["detail"] == "Admin write request failed CSRF validation."

    allowed_response = client.post(
        "/api/admin/users",
        headers={
            "Origin": "http://localhost:5173",
            "X-Admin-CSRF": session_payload["csrf_token"],
            "X-Admin-Session": session_payload["session_token"],
        },
        json={
            "username": "marie",
            "display_name": "Marie",
            "password": "Secur3Pass!",
        },
    )

    assert allowed_response.status_code == 201


def test_w20_rate_limits_auth_requests_by_client(tmp_path, monkeypatch):
    client = _client(
        tmp_path,
        monkeypatch,
        FRENCH_VOCAB_RATE_LIMIT_AUTH_PER_WINDOW="1",
        FRENCH_VOCAB_RATE_LIMIT_WINDOW_SECONDS="60",
    )

    payload = _register_payload()
    payload["username"] = "rate_limit_user"
    first_response = client.post("/api/auth/register", json=payload)
    second_response = client.post("/api/auth/register", json=payload)

    assert first_response.status_code == 201
    assert second_response.status_code == 429
    assert second_response.json()["detail"] == (
        "Too many authentication attempts. Try again later."
    )


def test_w20_rate_limit_middleware_prunes_expired_and_overflow_buckets():
    async def app(_scope, _receive, _send):
        return None

    middleware = RateLimitMiddleware(app)
    middleware._windows[("expired", "auth")] = _RequestWindow(reset_at=1.0, count=1)
    middleware._windows[("oldest", "sync")] = _RequestWindow(reset_at=10.0, count=1)
    middleware._windows[("newest", "admin")] = _RequestWindow(reset_at=20.0, count=1)

    middleware.prune_for_tests(now=2.0, max_buckets=1)

    assert list(middleware._windows) == [("newest", "admin")]


def test_w01_p0_rate_001_rate_limit_bucket_storage_is_bounded(tmp_path, monkeypatch):
    client = _client(
        tmp_path,
        monkeypatch,
        FRENCH_VOCAB_RATE_LIMIT_AUTH_PER_WINDOW="100",
        FRENCH_VOCAB_RATE_LIMIT_MAX_BUCKETS="3",
    )

    for index in range(30):
        response = client.post(
            "/api/auth/login",
            json={
                "username": f"missing-user-{index}",
                "password": "WrongPass1!",
                "device_id": "iphone-13",
                "device_name": "iPhone",
                "platform": "ios",
            },
        )
        assert response.status_code == 401

    assert len(auth_rate_limiter._attempts) <= 3

    limiter = SlidingWindowRateLimiter(max_buckets=3)
    policy = RateLimitPolicy(max_attempts=100, window_seconds=60)
    for index in range(30):
        limiter.check(f"sync-client-{index}", policy)

    assert len(limiter._attempts) <= 3


def test_w20_passwords_and_session_tokens_are_hash_only_at_rest(tmp_path, monkeypatch):
    client = _client(tmp_path, monkeypatch)

    response = client.post("/api/auth/register", json=_register_payload())

    assert response.status_code == 201
    payload = response.json()
    assert "password" not in payload
    assert payload["session_token"]

    db = sqlite3.connect(tmp_path / "server.sqlite")
    password_row = db.execute(
        "SELECT password_hash, password_salt, password_algorithm FROM user_passwords"
    ).fetchone()
    session_row = db.execute("SELECT session_token_hash FROM user_sessions").fetchone()
    db.close()

    assert password_row is not None
    assert password_row[0] != "Secur3Pass!"
    assert password_row[1] != "Secur3Pass!"
    assert password_row[2].startswith("pbkdf2_sha256_")
    assert session_row is not None
    assert session_row[0] != payload["session_token"]
    assert len(session_row[0]) == 64
