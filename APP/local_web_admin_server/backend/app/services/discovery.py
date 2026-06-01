from __future__ import annotations

from dataclasses import dataclass

from backend.app.config import ServerSettings
from backend.app.services.network import get_preferred_lan_ip

try:
    from zeroconf import Zeroconf
except Exception:  # pragma: no cover - optional dependency guard
    Zeroconf = None


@dataclass(frozen=True)
class DiscoveryStatus:
    enabled: bool
    status: str
    service_type: str
    service_name: str
    lan_ip: str | None = None
    error: str | None = None

    def to_dict(self) -> dict[str, str | bool | None]:
        return {
            "enabled": self.enabled,
            "status": self.status,
            "service_type": self.service_type,
            "service_name": self.service_name,
            "lan_ip": self.lan_ip,
            "error": self.error,
        }


class MdnsDiscoveryService:
    def __init__(self, settings: ServerSettings) -> None:
        self._settings = settings
        self.status = self._build_status("not_started" if settings.mdns_enabled else "disabled")

    def start(self) -> DiscoveryStatus:
        if not self._settings.mdns_enabled:
            self.status = self._build_status("disabled")
            return self.status

        if Zeroconf is None:
            self.status = self._build_status(
                "failed",
                error="zeroconf dependency is unavailable; manual IP connection still works.",
            )
            return self.status

        self.status = self._build_status("available")
        return self.status

    def stop(self) -> DiscoveryStatus:
        if not self._settings.mdns_enabled:
            self.status = self._build_status("disabled")
            return self.status
        self.status = self._build_status("stopped")
        return self.status

    def _build_status(self, status: str, error: str | None = None) -> DiscoveryStatus:
        return DiscoveryStatus(
            enabled=self._settings.mdns_enabled,
            status=status,
            service_type=self._settings.mdns_service_type,
            service_name=f"{self._settings.mdns_service_instance}.{self._settings.mdns_service_type}",
            lan_ip=get_preferred_lan_ip(),
            error=error,
        )
