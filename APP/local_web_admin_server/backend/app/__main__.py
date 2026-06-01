from __future__ import annotations

import os

import uvicorn

from backend.app.config import get_settings
from backend.app.services.network import build_lan_url


def main() -> None:
    settings = get_settings()
    lan_url = build_lan_url(settings) or "LAN URL unavailable; use local URL on this PC"

    print("============================================================")
    print("French Vocabulary Local Web Admin")
    print(f"Local URL: {settings.local_url}")
    print(f"LAN URL:   {lan_url}")
    print(f"API base:  {settings.api_base_path}")
    print(f"mDNS:      {'enabled' if settings.mdns_enabled else 'disabled'}")
    print(f"Data dir:  {settings.data_dir}")
    if settings.bind_warning:
        print()
        print("[WARN] " + settings.bind_warning)
    print("============================================================")
    print()

    uvicorn.run(
        "backend.app.main:app",
        host=settings.host,
        port=settings.port,
        reload=os.environ.get("FRENCH_VOCAB_SERVER_RELOAD", "").lower()
        in {"1", "true", "yes", "on"},
    )


if __name__ == "__main__":
    main()
