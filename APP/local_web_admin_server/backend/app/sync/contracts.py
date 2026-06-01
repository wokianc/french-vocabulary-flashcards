from __future__ import annotations

from typing import Protocol, runtime_checkable

from backend.app.repositories.sync_repository import PushSyncResult, SyncChange
from backend.app.schemas.sync import SyncChanges


@runtime_checkable
class SyncStateStore(Protocol):
    """Persistence boundary for sync, so local SQLite is not baked into the service API."""

    def apply_changes(
        self,
        *,
        user_id: str,
        device_record_id: str,
        changes: list[SyncChange],
        rejected_count_offset: int = 0,
    ) -> PushSyncResult:
        ...

    def pull_changes(self, *, user_id: str, since: str | None) -> SyncChanges:
        ...

    def log_pull(self, *, user_id: str, device_record_id: str) -> None:
        ...
