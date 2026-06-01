from __future__ import annotations

from dataclasses import dataclass
from enum import Enum
from typing import Iterable


class DeploymentMode(str, Enum):
    LOCAL_ONLY = "local_only"


class ReservedFeatureStatus(str, Enum):
    RESERVED_DISABLED = "reserved_disabled"


class FutureFeatureDisabled(RuntimeError):
    pass


@dataclass(frozen=True)
class ReservedFeature:
    feature_key: str
    label: str
    reason: str
    status: ReservedFeatureStatus = ReservedFeatureStatus.RESERVED_DISABLED

    def to_dict(self) -> dict[str, str]:
        return {
            "feature_key": self.feature_key,
            "label": self.label,
            "status": self.status.value,
            "reason": self.reason,
        }


RESERVED_FEATURES: tuple[ReservedFeature, ...] = (
    ReservedFeature(
        feature_key="cloud_library_upload",
        label="Cloud vocabulary uploads",
        reason="Reserved for a future cloud design; first version remains local/LAN only.",
    ),
    ReservedFeature(
        feature_key="library_sharing",
        label="Vocabulary sharing",
        reason="Reserved for future sharing workflows; no public sharing is implemented.",
    ),
    ReservedFeature(
        feature_key="marketplace",
        label="Vocabulary marketplace",
        reason="Out of scope for the first local server version.",
    ),
    ReservedFeature(
        feature_key="public_profiles",
        label="Public user profiles",
        reason="The local server has local accounts only, not public identities.",
    ),
    ReservedFeature(
        feature_key="internet_storage",
        label="Internet cloud storage",
        reason="Runtime storage is local data-dir based until a future approved cloud module.",
    ),
    ReservedFeature(
        feature_key="payments_subscriptions",
        label="Payments and subscriptions",
        reason="No billing surface exists in the local-only MVP.",
    ),
)

FORBIDDEN_PUBLIC_ROUTE_SEGMENTS = {
    "cloud",
    "share",
    "sharing",
    "marketplace",
    "public",
    "payments",
    "payment",
    "subscriptions",
    "subscription",
    "billing",
}


def server_capabilities() -> dict:
    return {
        "deployment_mode": DeploymentMode.LOCAL_ONLY.value,
        "local_admin": True,
        "mobile_api": True,
        "cloud_uploads": False,
        "sharing": False,
        "marketplace": False,
        "public_profiles": False,
        "internet_storage": False,
        "payments_subscriptions": False,
        "reserved_features": [feature.to_dict() for feature in RESERVED_FEATURES],
    }


def require_feature_enabled(feature_key: str) -> None:
    for feature in RESERVED_FEATURES:
        if feature.feature_key == feature_key:
            raise FutureFeatureDisabled(
                f"{feature.label} is reserved for future design and is not implemented."
            )
    raise FutureFeatureDisabled(f"Unknown future feature is not implemented: {feature_key}")


def find_forbidden_public_routes(route_paths: Iterable[str]) -> list[str]:
    blocked: list[str] = []
    for route_path in route_paths:
        segments = {
            segment.lower()
            for segment in route_path.split("/")
            if segment and not segment.startswith("{")
        }
        if segments & FORBIDDEN_PUBLIC_ROUTE_SEGMENTS:
            blocked.append(route_path)
    return sorted(blocked)
