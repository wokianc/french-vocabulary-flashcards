from __future__ import annotations

import socket

from backend.app.config import ServerSettings


def get_preferred_lan_ip() -> str | None:
    """Return a likely same-LAN IPv4 address without requiring internet access."""
    udp_socket = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        udp_socket.connect(("8.8.8.8", 80))
        ip_address = udp_socket.getsockname()[0]
        if _is_lan_candidate(ip_address):
            return ip_address
    except OSError:
        pass
    finally:
        udp_socket.close()

    hostname = socket.gethostname()
    try:
        _, _, addresses = socket.gethostbyname_ex(hostname)
    except OSError:
        return None

    for address in addresses:
        if _is_lan_candidate(address):
            return address
    return None


def build_lan_url(settings: ServerSettings, lan_ip: str | None = None) -> str | None:
    if settings.host in {"127.0.0.1", "localhost"}:
        return None
    address = lan_ip or get_preferred_lan_ip()
    if not address:
        return None
    return f"http://{address}:{settings.port}"


def build_manual_connection_url(settings: ServerSettings) -> str:
    return build_lan_url(settings) or settings.local_url


def _is_lan_candidate(address: str) -> bool:
    return bool(address) and not address.startswith("127.") and address != "0.0.0.0"
