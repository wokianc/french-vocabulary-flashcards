from __future__ import annotations

from pathlib import Path

import pytest
from fastapi.testclient import TestClient

from backend.app.config import get_settings
from backend.app.main import create_app
from backend.app.repositories.sync_repository import SyncRepository
from backend.app.services.future_capabilities import (
    FutureFeatureDisabled,
    find_forbidden_public_routes,
    require_feature_enabled,
    server_capabilities,
)
from backend.app.services.storage_paths import LocalStoragePaths, StoragePathError
from backend.app.sync.contracts import SyncStateStore


def _client(monkeypatch: pytest.MonkeyPatch, tmp_path: Path) -> TestClient:
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_DATA_DIR", str(tmp_path))
    monkeypatch.setenv("FRENCH_VOCAB_SERVER_MDNS_ENABLED", "0")
    get_settings.cache_clear()
    return TestClient(create_app())


def _build_payload(*, library_id: str = "default") -> dict:
    return {
        "library_id": library_id,
        "library_name": "Default French Library",
        "validation_error_count": 0,
        "groups": [
            {
                "group_id": "animals",
                "name": "Animals",
                "sort_order": 1,
                "card_keys": ["chat_fr"],
            }
        ],
        "cards": [
            {
                "card_key": "chat_fr",
                "french_word": "chat",
                "gender": "m",
                "zh_translation": "猫",
                "en_translation": "cat",
                "initial_familiarity": 0,
                "source_excel_file": "animals.xlsx",
                "source_sheet_name": "Animals",
                "source_row_number": 2,
                "media_assets": [],
            }
        ],
    }


def test_server_info_declares_local_only_capabilities(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        response = client.get("/api/server/info")

    assert response.status_code == 200
    capabilities = response.json()["capabilities"]
    assert capabilities["deployment_mode"] == "local_only"
    assert capabilities["local_admin"] is True
    assert capabilities["mobile_api"] is True
    assert capabilities["cloud_uploads"] is False
    assert capabilities["sharing"] is False
    assert capabilities["marketplace"] is False
    assert capabilities["public_profiles"] is False
    assert capabilities["internet_storage"] is False
    assert capabilities["payments_subscriptions"] is False
    assert {feature["feature_key"] for feature in capabilities["reserved_features"]} == {
        "cloud_library_upload",
        "library_sharing",
        "marketplace",
        "public_profiles",
        "internet_storage",
        "payments_subscriptions",
    }

    get_settings.cache_clear()


def test_no_cloud_sharing_marketplace_public_or_payment_routes_are_registered(
    monkeypatch,
    tmp_path,
):
    app = create_app()
    route_paths = [route.path for route in app.routes if hasattr(route, "path")]
    assert find_forbidden_public_routes(route_paths) == []

    with _client(monkeypatch, tmp_path) as client:
        for path in (
            "/api/cloud/library-upload",
            "/api/sharing/libraries",
            "/api/marketplace",
            "/api/public/profiles",
            "/api/payments/subscriptions",
        ):
            response = client.post(path)
            assert response.status_code == 404
            assert response.json() == {"detail": "API endpoint not found"}

    get_settings.cache_clear()


def test_reserved_future_features_are_explicitly_disabled():
    capabilities = server_capabilities()
    assert capabilities["deployment_mode"] == "local_only"

    with pytest.raises(FutureFeatureDisabled, match="not implemented"):
        require_feature_enabled("cloud_library_upload")

    with pytest.raises(FutureFeatureDisabled, match="not implemented"):
        require_feature_enabled("library_sharing")


def test_local_storage_paths_keep_runtime_assets_under_data_dir(tmp_path):
    storage = LocalStoragePaths(tmp_path)
    storage.ensure_runtime_directories()

    assert storage.import_plans_dir == tmp_path / "import_plans"
    assert storage.bundles_dir == tmp_path / "bundles"
    assert storage.media_type_dir("image") == tmp_path / "media" / "images"
    assert storage.media_type_dir("audio") == tmp_path / "media" / "audio"
    assert storage.library_version_dir("default", "20260512T120000Z_abcd1234") == (
        tmp_path / "libraries" / "default" / "20260512T120000Z_abcd1234"
    )
    assert storage.bundle_relative_path("default", "20260512T120000Z_abcd1234") == Path(
        "bundles/default_20260512T120000Z_abcd1234.zip"
    )
    assert storage.resolve_runtime_path("media/images/chat.jpg") == (
        tmp_path / "media" / "images" / "chat.jpg"
    )

    with pytest.raises(StoragePathError):
        storage.resolve_runtime_path("../secret.txt")

    with pytest.raises(StoragePathError):
        storage.resolve_runtime_path(tmp_path.parent / "secret.txt")


def test_library_build_rejects_storage_unsafe_library_id(monkeypatch, tmp_path):
    with _client(monkeypatch, tmp_path) as client:
        response = client.post("/api/library/build", json=_build_payload(library_id="../cloud"))

    assert response.status_code == 422
    assert list((tmp_path / "bundles").glob("*.zip")) == []

    get_settings.cache_clear()


def test_sync_repository_satisfies_sync_state_store_protocol(tmp_path):
    repository = SyncRepository(tmp_path / "server.sqlite")

    assert isinstance(repository, SyncStateStore)
