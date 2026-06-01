from __future__ import annotations

from datetime import UTC, datetime
from http import HTTPStatus

from backend.app.repositories.sync_repository import (
    RejectedSyncChange,
    SyncChange,
)
from backend.app.schemas.sync import (
    SyncFullRequest,
    SyncFullResponse,
    SyncPullResponse,
    SyncPushRequest,
    SyncPushResponse,
)
from backend.app.services.auth_service import AuthService, AuthServiceError, AuthSession
from backend.app.sync.contracts import SyncStateStore


ALLOWED_FIELD_KEYS = {
    "french_word",
    "gender",
    "zh_translation",
    "en_translation",
    "concept_explanation",
    "example1_fr",
    "example1_zh",
    "example1_en",
    "example2_fr",
    "example2_zh",
    "example2_en",
    "masc_singular",
    "masc_plural",
    "fem_singular",
    "fem_plural",
}

ALLOWED_ELEMENT_KEYS = ALLOWED_FIELD_KEYS | {
    "translation_block",
    "examples_block",
    "noun_forms_block",
    "image",
    "images",
    "word_audio",
    "example1_audio",
    "example2_audio",
}


class SyncServiceError(Exception):
    def __init__(self, status_code: int, detail: str) -> None:
        self.status_code = status_code
        self.detail = detail
        super().__init__(detail)


class SyncService:
    def __init__(
        self,
        *,
        auth_service: AuthService,
        sync_repository: SyncStateStore,
    ) -> None:
        self._auth_service = auth_service
        self._sync_repository = sync_repository

    def push(self, *, credential: str, request: SyncPushRequest) -> SyncPushResponse:
        session = self._require_refreshed_session(credential)
        self._validate_device_binding(session=session, request_device_id=request.device_id)
        valid_changes, rejected_changes = self._build_changes(request)
        result = self._sync_repository.apply_changes(
            user_id=session.user_id,
            device_record_id=session.device_record_id,
            changes=valid_changes,
            rejected_count_offset=len(rejected_changes),
        )
        merged_rejections = [*rejected_changes, *result.rejected_changes]
        return SyncPushResponse(
            accepted_count=result.accepted_count,
            rejected_count=len(merged_rejections),
            ignored_count=result.ignored_count,
            server_time=result.server_time,
            session_expires_at=session.expires_at,
            rejected_changes=[
                {
                    "entity_type": rejected.entity_type,
                    "entity_key": rejected.entity_key,
                    "reason": rejected.reason,
                }
                for rejected in merged_rejections
            ],
            rejections=[
                {
                    "entity_type": rejected.entity_type,
                    "entity_key": rejected.entity_key,
                    "reason": rejected.reason,
                }
                for rejected in merged_rejections
            ],
        )

    def pull(self, *, credential: str, since: str | None) -> SyncPullResponse:
        session = self._require_refreshed_session(credential)
        normalized_since = self._normalize_optional_since(since)
        changes = self._sync_repository.pull_changes(user_id=session.user_id, since=normalized_since)
        self._sync_repository.log_pull(
            user_id=session.user_id,
            device_record_id=session.device_record_id,
        )
        return SyncPullResponse(
            server_time=_utc_now(),
            session_expires_at=session.expires_at,
            changes=changes,
        )

    def full(self, *, credential: str, request: SyncFullRequest) -> SyncFullResponse:
        push_response = self.push(credential=credential, request=request)
        pull_response = self.pull(
            credential=credential,
            since=request.since or request.last_sync_at,
        )
        return SyncFullResponse(push=push_response, pull=pull_response)

    def _require_refreshed_session(self, credential: str) -> AuthSession:
        try:
            return self._auth_service.refresh(credential)
        except AuthServiceError as exc:
            raise SyncServiceError(exc.status_code, exc.detail) from exc

    def _validate_device_binding(
        self,
        *,
        session: AuthSession,
        request_device_id: str | None,
    ) -> None:
        if request_device_id is not None and request_device_id != session.device_id:
            raise SyncServiceError(HTTPStatus.FORBIDDEN, "Sync device does not match session")

    def _normalize_optional_since(self, since: str | None) -> str | None:
        if since is None:
            return None
        normalized_since = _normalize_timestamp(since)
        if normalized_since is None:
            raise SyncServiceError(HTTPStatus.BAD_REQUEST, "Invalid since timestamp")
        return normalized_since

    def _build_changes(
        self,
        request: SyncPushRequest,
    ) -> tuple[list[SyncChange], list[RejectedSyncChange]]:
        changes: list[SyncChange] = []
        rejected: list[RejectedSyncChange] = []

        for item in request.changes.user_card_state:
            updated_at = _normalize_timestamp(item.updated_at)
            if updated_at is None:
                rejected.append(
                    RejectedSyncChange("user_card_state", item.card_key, "invalid_updated_at")
                )
                continue
            if not 0 <= item.familiarity <= 10:
                rejected.append(
                    RejectedSyncChange("user_card_state", item.card_key, "invalid_familiarity")
                )
                continue
            changes.append(
                SyncChange(
                    entity_type="user_card_state",
                    entity_key=item.card_key,
                    operation="upsert",
                    payload={
                        "card_key": item.card_key,
                        "familiarity": item.familiarity,
                        "is_mastered": _coalesce_bool(item.is_mastered, item.mastered, False),
                        "is_deleted_global": _coalesce_bool(
                            item.is_deleted_global,
                            item.deleted,
                            False,
                        ),
                        "last_studied_at": item.last_studied_at,
                        "updated_at": updated_at,
                    },
                    updated_at=updated_at,
                )
            )

        for item in request.changes.user_deleted_cards:
            updated_at = _normalize_timestamp(item.updated_at)
            if updated_at is None:
                rejected.append(
                    RejectedSyncChange("user_deleted_card", item.card_key, "invalid_updated_at")
                )
                continue
            is_deleted_global = _coalesce_bool(
                item.is_deleted_global,
                item.deleted,
                True,
            )
            changes.append(
                SyncChange(
                    entity_type="user_deleted_card",
                    entity_key=item.card_key,
                    operation="delete",
                    payload={
                        "card_key": item.card_key,
                        "is_deleted_global": is_deleted_global,
                        "updated_at": updated_at,
                    },
                    updated_at=updated_at,
                )
            )

        for item in request.changes.user_element_visibility:
            entity_key = f"{item.card_key}:{item.element_key}"
            updated_at = _normalize_timestamp(item.updated_at)
            if updated_at is None:
                rejected.append(
                    RejectedSyncChange(
                        "user_element_visibility",
                        entity_key,
                        "invalid_updated_at",
                    )
                )
                continue
            if item.element_key not in ALLOWED_ELEMENT_KEYS:
                rejected.append(
                    RejectedSyncChange(
                        "user_element_visibility",
                        entity_key,
                        "invalid_element_key",
                    )
                )
                continue
            changes.append(
                SyncChange(
                    entity_type="user_element_visibility",
                    entity_key=entity_key,
                    operation="upsert",
                    payload={
                        "card_key": item.card_key,
                        "element_key": item.element_key,
                        "is_visible": item.is_visible,
                        "updated_at": updated_at,
                    },
                    updated_at=updated_at,
                )
            )

        for item in request.changes.user_image_state:
            current_image_index = item.current_image_index or item.active_image_index or 1
            updated_at = _normalize_timestamp(item.updated_at)
            if updated_at is None:
                rejected.append(
                    RejectedSyncChange(
                        "user_image_state",
                        item.card_key,
                        "invalid_updated_at",
                    )
                )
                continue
            if not 1 <= current_image_index <= 4:
                rejected.append(
                    RejectedSyncChange(
                        "user_image_state",
                        item.card_key,
                        "invalid_image_index",
                    )
                )
                continue
            changes.append(
                SyncChange(
                    entity_type="user_image_state",
                    entity_key=item.card_key,
                    operation="upsert",
                    payload={
                        "card_key": item.card_key,
                        "current_image_index": current_image_index,
                        "is_hidden": item.is_hidden,
                        "updated_at": updated_at,
                    },
                    updated_at=updated_at,
                )
            )

        for item in request.changes.user_text_overrides:
            entity_key = f"{item.card_key}:{item.field_key}"
            updated_at = _normalize_timestamp(item.updated_at)
            if updated_at is None:
                rejected.append(
                    RejectedSyncChange(
                        "user_text_override",
                        entity_key,
                        "invalid_updated_at",
                    )
                )
                continue
            if item.field_key not in ALLOWED_FIELD_KEYS:
                rejected.append(
                    RejectedSyncChange(
                        "user_text_override",
                        entity_key,
                        "invalid_field_key",
                    )
                )
                continue
            changes.append(
                SyncChange(
                    entity_type="user_text_override",
                    entity_key=entity_key,
                    operation="delete" if item.override_text is None else "upsert",
                    payload={
                        "card_key": item.card_key,
                        "field_key": item.field_key,
                        "override_text": item.override_text,
                        "updated_at": updated_at,
                    },
                    updated_at=updated_at,
                )
            )

        for item in request.changes.user_group_removed_cards:
            group_id = item.group_id or item.mobile_group_id
            entity_key = f"{group_id or 'missing-group'}:{item.card_key}"
            updated_at = _normalize_timestamp(item.updated_at)
            if updated_at is None:
                rejected.append(
                    RejectedSyncChange("user_group_removal", entity_key, "invalid_updated_at")
                )
                continue
            if not group_id:
                rejected.append(
                    RejectedSyncChange("user_group_removal", entity_key, "missing_group_id")
                )
                continue
            is_removed = _coalesce_bool(item.is_removed, item.removed, True)
            changes.append(
                SyncChange(
                    entity_type="user_group_removal",
                    entity_key=entity_key,
                    operation="remove" if is_removed else "delete",
                    payload={
                        "group_id": group_id,
                        "card_key": item.card_key,
                        "is_removed": is_removed,
                        "updated_at": updated_at,
                    },
                    updated_at=updated_at,
                )
            )

        return changes, rejected


def _coalesce_bool(*values: bool | None) -> bool:
    for value in values:
        if value is not None:
            return value
    return False


def _normalize_timestamp(value: str) -> str | None:
    try:
        parsed = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    if parsed.tzinfo is None:
        parsed = parsed.replace(tzinfo=UTC)
    return parsed.astimezone(UTC).isoformat()


def _utc_now() -> str:
    return datetime.now(UTC).isoformat()
