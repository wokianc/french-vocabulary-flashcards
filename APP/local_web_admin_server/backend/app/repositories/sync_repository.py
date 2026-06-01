from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path
from uuid import uuid4

from backend.app.db.connection import open_connection, transaction
from backend.app.db.migrations import initialize_database
from backend.app.schemas.sync import (
    SyncChanges,
    UserCardStateChange,
    UserDeletedCardChange,
    UserElementVisibilityChange,
    UserGroupRemovedCardChange,
    UserImageStateChange,
    UserTextOverrideChange,
)


@dataclass(frozen=True)
class SyncChange:
    entity_type: str
    entity_key: str
    operation: str
    payload: dict
    updated_at: str


@dataclass(frozen=True)
class RejectedSyncChange:
    entity_type: str
    entity_key: str
    reason: str


@dataclass(frozen=True)
class PushSyncResult:
    accepted_count: int
    ignored_count: int
    rejected_changes: list[RejectedSyncChange]
    server_time: str


EXISTENCE_CHECK_SQL = {
    ("cards", "card_key"): "SELECT 1 FROM cards WHERE card_key = ?",
    ("mobile_groups", "id"): "SELECT 1 FROM mobile_groups WHERE id = ?",
}


class SyncRepository:
    def __init__(self, database_path: Path) -> None:
        self._database_path = database_path
        initialize_database(database_path)

    def apply_changes(
        self,
        *,
        user_id: str,
        device_record_id: str,
        changes: list[SyncChange],
        rejected_count_offset: int = 0,
    ) -> PushSyncResult:
        now = _utc_now()
        accepted_count = 0
        ignored_count = 0
        rejected_changes: list[RejectedSyncChange] = []

        with transaction(self._database_path) as connection:
            for change in changes:
                validation_error = _validate_change(connection, change)
                if validation_error is not None:
                    rejected_changes.append(validation_error)
                    continue

                existing_updated_at = _existing_updated_at(connection, user_id, change)
                if existing_updated_at and _is_stale(change.updated_at, existing_updated_at):
                    ignored_count += 1
                    rejected_changes.append(
                        RejectedSyncChange(
                            entity_type=change.entity_type,
                            entity_key=change.entity_key,
                            reason="stale_update",
                        )
                    )
                    continue

                _apply_change(connection, user_id, change)
                _insert_sync_event(connection, user_id, device_record_id, change, now)
                accepted_count += 1

            rejected_count = rejected_count_offset + len(rejected_changes)
            status = "success" if rejected_count == 0 else "partial"
            _insert_sync_log(
                connection,
                user_id=user_id,
                device_record_id=device_record_id,
                direction="push",
                status=status,
                accepted_count=accepted_count,
                rejected_count=rejected_count,
                error_message=None,
                now=now,
            )

        return PushSyncResult(
            accepted_count=accepted_count,
            ignored_count=ignored_count,
            rejected_changes=rejected_changes,
            server_time=now,
        )

    def pull_changes(self, *, user_id: str, since: str | None) -> SyncChanges:
        connection = open_connection(self._database_path)
        try:
            return SyncChanges(
                user_card_state=[
                    _card_state_from_row(row)
                    for row in connection.execute(
                        f"""
                        SELECT card_key, familiarity, mastered, deleted, last_studied_at, updated_at
                        FROM user_card_states
                        WHERE user_id = ? {_since_clause(since)}
                        ORDER BY updated_at, card_key
                        """,
                        _since_params(user_id, since),
                    ).fetchall()
                ],
                user_deleted_cards=[
                    _deleted_card_from_row(row)
                    for row in connection.execute(
                        f"""
                        SELECT card_key, deleted, updated_at
                        FROM user_card_states
                        WHERE user_id = ?
                          AND deleted = 1
                          {_since_clause(since, prefix="AND")}
                        ORDER BY updated_at, card_key
                        """,
                        _since_params(user_id, since),
                    ).fetchall()
                ],
                user_element_visibility=[
                    _visibility_from_row(row)
                    for row in connection.execute(
                        f"""
                        SELECT card_key, element_key, is_visible, updated_at
                        FROM user_element_visibility_states
                        WHERE user_id = ? {_since_clause(since)}
                        ORDER BY updated_at, card_key, element_key
                        """,
                        _since_params(user_id, since),
                    ).fetchall()
                ],
                user_image_state=[
                    _image_state_from_row(row)
                    for row in connection.execute(
                        f"""
                        SELECT card_key, active_image_index, is_hidden, updated_at
                        FROM user_image_states
                        WHERE user_id = ? {_since_clause(since)}
                        ORDER BY updated_at, card_key
                        """,
                        _since_params(user_id, since),
                    ).fetchall()
                ],
                user_text_overrides=_text_overrides_for_pull(
                    connection,
                    user_id=user_id,
                    since=since,
                ),
                user_group_removed_cards=_group_removals_for_pull(
                    connection,
                    user_id=user_id,
                    since=since,
                ),
            )
        finally:
            connection.close()

    def log_pull(self, *, user_id: str, device_record_id: str) -> None:
        now = _utc_now()
        with transaction(self._database_path) as connection:
            _insert_sync_log(
                connection,
                user_id=user_id,
                device_record_id=device_record_id,
                direction="pull",
                status="success",
                accepted_count=0,
                rejected_count=0,
                error_message=None,
                now=now,
            )


def _text_overrides_for_pull(
    connection,
    *,
    user_id: str,
    since: str | None,
) -> list[UserTextOverrideChange]:
    changes = [
        _text_override_from_row(row)
        for row in connection.execute(
            f"""
            SELECT card_key, field_key, override_text, updated_at
            FROM user_text_overrides
            WHERE user_id = ? {_since_clause(since)}
            ORDER BY updated_at, card_key, field_key
            """,
            _since_params(user_id, since),
        ).fetchall()
    ]
    changes.extend(
        _text_override_from_delete_event(row)
        for row in connection.execute(
            f"""
            SELECT entity_key, payload_json, updated_at
            FROM sync_events
            WHERE user_id = ?
              AND entity_type = 'user_text_override'
              AND operation = 'delete'
              {_since_clause(since, prefix="AND")}
            ORDER BY updated_at, entity_key
            """,
            _since_params(user_id, since),
        ).fetchall()
    )
    return sorted(
        changes,
        key=lambda item: (item.updated_at, item.card_key, item.field_key),
    )


def _group_removals_for_pull(
    connection,
    *,
    user_id: str,
    since: str | None,
) -> list[UserGroupRemovedCardChange]:
    changes = [
        _group_removal_from_row(row)
        for row in connection.execute(
            f"""
            SELECT mobile_group_id, card_key, removed_at, updated_at
            FROM user_group_removals
            WHERE user_id = ? {_since_clause(since)}
            ORDER BY updated_at, mobile_group_id, card_key
            """,
            _since_params(user_id, since),
        ).fetchall()
    ]
    changes.extend(
        _group_removal_from_delete_event(row)
        for row in connection.execute(
            f"""
            SELECT entity_key, payload_json, updated_at
            FROM sync_events
            WHERE user_id = ?
              AND entity_type = 'user_group_removal'
              AND operation = 'delete'
              {_since_clause(since, prefix="AND")}
            ORDER BY updated_at, entity_key
            """,
            _since_params(user_id, since),
        ).fetchall()
    )
    return sorted(
        changes,
        key=lambda item: (item.updated_at, item.group_id, item.card_key),
    )


def _validate_change(connection, change: SyncChange) -> RejectedSyncChange | None:
    payload = change.payload
    card_key = payload.get("card_key")
    if isinstance(card_key, str) and not _record_exists(connection, "cards", "card_key", card_key):
        return RejectedSyncChange(change.entity_type, change.entity_key, "unknown_card_key")

    if change.entity_type == "user_group_removal":
        group_id = payload.get("group_id")
        if isinstance(group_id, str) and not _record_exists(connection, "mobile_groups", "id", group_id):
            return RejectedSyncChange(change.entity_type, change.entity_key, "unknown_group_id")

    return None


def _record_exists(connection, table_name: str, key_column: str, key_value: str) -> bool:
    sql = EXISTENCE_CHECK_SQL[(table_name, key_column)]
    row = connection.execute(
        sql,
        (key_value,),
    ).fetchone()
    return row is not None


def _existing_updated_at(connection, user_id: str, change: SyncChange) -> str | None:
    payload = change.payload
    if change.entity_type in {"user_card_state", "user_deleted_card"}:
        return _scalar(
            connection,
            """
            SELECT updated_at
            FROM user_card_states
            WHERE user_id = ? AND card_key = ?
            """,
            (user_id, payload["card_key"]),
        )
    if change.entity_type == "user_element_visibility":
        return _scalar(
            connection,
            """
            SELECT updated_at
            FROM user_element_visibility_states
            WHERE user_id = ? AND card_key = ? AND element_key = ?
            """,
            (user_id, payload["card_key"], payload["element_key"]),
        )
    if change.entity_type == "user_image_state":
        return _scalar(
            connection,
            """
            SELECT updated_at
            FROM user_image_states
            WHERE user_id = ? AND card_key = ?
            """,
            (user_id, payload["card_key"]),
        )
    if change.entity_type == "user_text_override":
        return _latest_updated_at(
            _scalar(
                connection,
                """
                SELECT updated_at
                FROM user_text_overrides
                WHERE user_id = ? AND card_key = ? AND field_key = ?
                """,
                (user_id, payload["card_key"], payload["field_key"]),
            ),
            _latest_delete_event_updated_at(
                connection,
                user_id=user_id,
                entity_type=change.entity_type,
                entity_key=change.entity_key,
            ),
        )
    if change.entity_type == "user_group_removal":
        return _latest_updated_at(
            _scalar(
                connection,
                """
                SELECT updated_at
                FROM user_group_removals
                WHERE user_id = ? AND mobile_group_id = ? AND card_key = ?
                """,
                (user_id, payload["group_id"], payload["card_key"]),
            ),
            _latest_delete_event_updated_at(
                connection,
                user_id=user_id,
                entity_type=change.entity_type,
                entity_key=change.entity_key,
            ),
        )
    return None


def _apply_change(connection, user_id: str, change: SyncChange) -> None:
    if change.entity_type == "user_card_state":
        _upsert_card_state(connection, user_id, change)
    elif change.entity_type == "user_deleted_card":
        _upsert_deleted_card(connection, user_id, change)
    elif change.entity_type == "user_element_visibility":
        _upsert_visibility(connection, user_id, change)
    elif change.entity_type == "user_image_state":
        _upsert_image_state(connection, user_id, change)
    elif change.entity_type == "user_text_override":
        _upsert_or_delete_text_override(connection, user_id, change)
    elif change.entity_type == "user_group_removal":
        _upsert_or_delete_group_removal(connection, user_id, change)


def _upsert_card_state(connection, user_id: str, change: SyncChange) -> None:
    payload = change.payload
    connection.execute(
        """
        INSERT INTO user_card_states (
          id, user_id, card_key, familiarity, mastered, deleted, last_studied_at, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, card_key) DO UPDATE SET
          familiarity = excluded.familiarity,
          mastered = excluded.mastered,
          deleted = excluded.deleted,
          last_studied_at = excluded.last_studied_at,
          updated_at = excluded.updated_at
        """,
        (
            str(uuid4()),
            user_id,
            payload["card_key"],
            payload["familiarity"],
            int(payload["is_mastered"]),
            int(payload["is_deleted_global"]),
            payload.get("last_studied_at"),
            change.updated_at,
        ),
    )


def _upsert_deleted_card(connection, user_id: str, change: SyncChange) -> None:
    payload = change.payload
    connection.execute(
        """
        INSERT INTO user_card_states (
          id, user_id, card_key, familiarity, mastered, deleted, last_studied_at, updated_at
        )
        VALUES (?, ?, ?, 0, 0, ?, NULL, ?)
        ON CONFLICT(user_id, card_key) DO UPDATE SET
          deleted = excluded.deleted,
          updated_at = excluded.updated_at
        """,
        (
            str(uuid4()),
            user_id,
            payload["card_key"],
            int(payload["is_deleted_global"]),
            change.updated_at,
        ),
    )


def _upsert_visibility(connection, user_id: str, change: SyncChange) -> None:
    payload = change.payload
    connection.execute(
        """
        INSERT INTO user_element_visibility_states (
          id, user_id, card_key, element_key, is_visible, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, card_key, element_key) DO UPDATE SET
          is_visible = excluded.is_visible,
          updated_at = excluded.updated_at
        """,
        (
            str(uuid4()),
            user_id,
            payload["card_key"],
            payload["element_key"],
            int(payload["is_visible"]),
            change.updated_at,
        ),
    )


def _upsert_image_state(connection, user_id: str, change: SyncChange) -> None:
    payload = change.payload
    connection.execute(
        """
        INSERT INTO user_image_states (
          id, user_id, card_key, active_image_index, is_hidden, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, card_key) DO UPDATE SET
          active_image_index = excluded.active_image_index,
          is_hidden = excluded.is_hidden,
          updated_at = excluded.updated_at
        """,
        (
            str(uuid4()),
            user_id,
            payload["card_key"],
            payload["current_image_index"],
            int(payload["is_hidden"]),
            change.updated_at,
        ),
    )


def _upsert_or_delete_text_override(connection, user_id: str, change: SyncChange) -> None:
    payload = change.payload
    if change.operation == "delete":
        connection.execute(
            """
            DELETE FROM user_text_overrides
            WHERE user_id = ? AND card_key = ? AND field_key = ?
            """,
            (user_id, payload["card_key"], payload["field_key"]),
        )
        return

    connection.execute(
        """
        INSERT INTO user_text_overrides (
          id, user_id, card_key, field_key, override_text, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, card_key, field_key) DO UPDATE SET
          override_text = excluded.override_text,
          updated_at = excluded.updated_at
        """,
        (
            str(uuid4()),
            user_id,
            payload["card_key"],
            payload["field_key"],
            payload["override_text"],
            change.updated_at,
        ),
    )


def _upsert_or_delete_group_removal(connection, user_id: str, change: SyncChange) -> None:
    payload = change.payload
    if not payload["is_removed"]:
        connection.execute(
            """
            DELETE FROM user_group_removals
            WHERE user_id = ? AND mobile_group_id = ? AND card_key = ?
            """,
            (user_id, payload["group_id"], payload["card_key"]),
        )
        return

    connection.execute(
        """
        INSERT INTO user_group_removals (
          id, user_id, mobile_group_id, card_key, removed_at, updated_at
        )
        VALUES (?, ?, ?, ?, ?, ?)
        ON CONFLICT(user_id, mobile_group_id, card_key) DO UPDATE SET
          removed_at = excluded.removed_at,
          updated_at = excluded.updated_at
        """,
        (
            str(uuid4()),
            user_id,
            payload["group_id"],
            payload["card_key"],
            change.updated_at,
            change.updated_at,
        ),
    )


def _insert_sync_event(connection, user_id: str, device_record_id: str, change: SyncChange, now: str) -> None:
    connection.execute(
        """
        INSERT INTO sync_events (
          id, user_id, device_record_id, entity_type, entity_key, operation,
          payload_json, updated_at, created_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        (
            str(uuid4()),
            user_id,
            device_record_id,
            change.entity_type,
            change.entity_key,
            change.operation,
            json.dumps(change.payload, ensure_ascii=False),
            change.updated_at,
            now,
        ),
    )


def _insert_sync_log(
    connection,
    *,
    user_id: str,
    device_record_id: str,
    direction: str,
    status: str,
    accepted_count: int,
    rejected_count: int,
    error_message: str | None,
    now: str,
) -> None:
    connection.execute(
        """
        INSERT INTO sync_logs (
          id, user_id, device_record_id, direction, status, accepted_count,
          rejected_count, error_message, started_at, finished_at
        )
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """,
        (
            str(uuid4()),
            user_id,
            device_record_id,
            direction,
            status,
            accepted_count,
            rejected_count,
            error_message,
            now,
            now,
        ),
    )


def _scalar(connection, sql: str, params: tuple) -> str | None:
    row = connection.execute(sql, params).fetchone()
    return None if row is None else str(row[0])


def _since_clause(since: str | None, *, prefix: str = "AND") -> str:
    return f"{prefix} updated_at > ?" if since else ""


def _since_params(user_id: str, since: str | None) -> tuple:
    if since:
        return (user_id, since)
    return (user_id,)


def _card_state_from_row(row) -> UserCardStateChange:
    return UserCardStateChange(
        card_key=row["card_key"],
        familiarity=int(row["familiarity"]),
        is_mastered=bool(row["mastered"]),
        mastered=bool(row["mastered"]),
        is_deleted_global=bool(row["deleted"]),
        deleted=bool(row["deleted"]),
        last_studied_at=row["last_studied_at"],
        updated_at=row["updated_at"],
    )


def _deleted_card_from_row(row) -> UserDeletedCardChange:
    return UserDeletedCardChange(
        card_key=row["card_key"],
        is_deleted_global=bool(row["deleted"]),
        deleted=bool(row["deleted"]),
        updated_at=row["updated_at"],
    )


def _visibility_from_row(row) -> UserElementVisibilityChange:
    return UserElementVisibilityChange(
        card_key=row["card_key"],
        element_key=row["element_key"],
        is_visible=bool(row["is_visible"]),
        updated_at=row["updated_at"],
    )


def _image_state_from_row(row) -> UserImageStateChange:
    return UserImageStateChange(
        card_key=row["card_key"],
        current_image_index=int(row["active_image_index"]),
        active_image_index=int(row["active_image_index"]),
        is_hidden=bool(row["is_hidden"]),
        updated_at=row["updated_at"],
    )


def _text_override_from_row(row) -> UserTextOverrideChange:
    return UserTextOverrideChange(
        card_key=row["card_key"],
        field_key=row["field_key"],
        override_text=row["override_text"],
        updated_at=row["updated_at"],
    )


def _text_override_from_delete_event(row) -> UserTextOverrideChange:
    payload = _event_payload(row)
    card_key = str(payload.get("card_key") or row["entity_key"].split(":", 1)[0])
    field_key = str(payload.get("field_key") or row["entity_key"].split(":", 1)[1])
    return UserTextOverrideChange(
        card_key=card_key,
        field_key=field_key,
        override_text=None,
        updated_at=str(payload.get("updated_at") or row["updated_at"]),
    )


def _group_removal_from_row(row) -> UserGroupRemovedCardChange:
    return UserGroupRemovedCardChange(
        group_id=row["mobile_group_id"],
        mobile_group_id=row["mobile_group_id"],
        card_key=row["card_key"],
        is_removed=True,
        removed=True,
        updated_at=row["updated_at"],
    )


def _group_removal_from_delete_event(row) -> UserGroupRemovedCardChange:
    payload = _event_payload(row)
    group_id, card_key = row["entity_key"].split(":", 1)
    group_id = str(payload.get("group_id") or group_id)
    card_key = str(payload.get("card_key") or card_key)
    return UserGroupRemovedCardChange(
        group_id=group_id,
        mobile_group_id=group_id,
        card_key=card_key,
        is_removed=False,
        removed=False,
        updated_at=str(payload.get("updated_at") or row["updated_at"]),
    )


def _event_payload(row) -> dict:
    payload = json.loads(row["payload_json"])
    return payload if isinstance(payload, dict) else {}


def _latest_delete_event_updated_at(
    connection,
    *,
    user_id: str,
    entity_type: str,
    entity_key: str,
) -> str | None:
    return _scalar(
        connection,
        """
        SELECT updated_at
        FROM sync_events
        WHERE user_id = ?
          AND entity_type = ?
          AND entity_key = ?
          AND operation = 'delete'
        ORDER BY updated_at DESC
        LIMIT 1
        """,
        (user_id, entity_type, entity_key),
    )


def _latest_updated_at(*values: str | None) -> str | None:
    present = [value for value in values if value is not None]
    if not present:
        return None
    return max(present, key=_parse_datetime)


def _is_stale(candidate: str, existing: str) -> bool:
    return _parse_datetime(candidate) < _parse_datetime(existing)


def _parse_datetime(value: str) -> datetime:
    normalized = value.replace("Z", "+00:00")
    parsed = datetime.fromisoformat(normalized)
    if parsed.tzinfo is None:
        return parsed.replace(tzinfo=UTC)
    return parsed.astimezone(UTC)


def _utc_now() -> str:
    return datetime.now(UTC).isoformat()
