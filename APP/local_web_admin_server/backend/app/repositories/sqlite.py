from __future__ import annotations

import sqlite3
from uuid import uuid4

from backend.app.models import (
    CardRecord,
    LibraryRecord,
    UserCardStateRecord,
    UserRecord,
)


class SettingsRepository:
    def __init__(self, connection: sqlite3.Connection) -> None:
        self.connection = connection

    def get(self, key: str, default: str | None = None) -> str | None:
        row = self.connection.execute(
            "SELECT value FROM server_settings WHERE key = ?",
            (key,),
        ).fetchone()
        if row is None:
            return default
        return str(row["value"])

    def set(self, key: str, value: str, value_type: str = "string") -> None:
        self.connection.execute(
            """
            INSERT INTO server_settings (key, value, value_type, updated_at)
            VALUES (?, ?, ?, CURRENT_TIMESTAMP)
            ON CONFLICT(key) DO UPDATE SET
                value = excluded.value,
                value_type = excluded.value_type,
                updated_at = CURRENT_TIMESTAMP
            """,
            (key, value, value_type),
        )
        self.connection.commit()


class LibraryRepository:
    def __init__(self, connection: sqlite3.Connection) -> None:
        self.connection = connection

    def create(self, name: str, library_id: str | None = None) -> LibraryRecord:
        resolved_id = library_id or str(uuid4())
        self.connection.execute(
            "INSERT INTO libraries (id, name) VALUES (?, ?)",
            (resolved_id, name),
        )
        self.connection.commit()
        return self.get(resolved_id)

    def get(self, library_id: str) -> LibraryRecord:
        row = self.connection.execute(
            """
            SELECT id, name, active_version_id, created_at, updated_at
            FROM libraries
            WHERE id = ?
            """,
            (library_id,),
        ).fetchone()
        if row is None:
            raise LookupError(f"Library not found: {library_id}")
        return _library_from_row(row)


class CardRepository:
    def __init__(self, connection: sqlite3.Connection) -> None:
        self.connection = connection

    def create_noun(
        self,
        *,
        library_id: str,
        card_key: str,
        french_word: str,
        gender: str,
        zh_translation: str | None = None,
        en_translation: str | None = None,
        concept_explanation: str | None = None,
        initial_familiarity: int = 0,
        card_id: str | None = None,
    ) -> CardRecord:
        resolved_id = card_id or str(uuid4())
        with self.connection:
            self.connection.execute(
                """
                INSERT INTO cards (
                    id,
                    library_id,
                    card_key,
                    french_word,
                    zh_translation,
                    en_translation,
                    concept_explanation,
                    initial_familiarity
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    resolved_id,
                    library_id,
                    card_key,
                    french_word,
                    zh_translation,
                    en_translation,
                    concept_explanation,
                    initial_familiarity,
                ),
            )
            self.connection.execute(
                "INSERT INTO noun_details (card_key, gender) VALUES (?, ?)",
                (card_key, gender),
            )
        return self.get(card_key)

    def get(self, card_key: str) -> CardRecord:
        row = self.connection.execute(
            """
            SELECT
                cards.id,
                cards.library_id,
                cards.card_key,
                cards.french_word,
                noun_details.gender,
                cards.initial_familiarity
            FROM cards
            JOIN noun_details ON noun_details.card_key = cards.card_key
            WHERE cards.card_key = ?
            """,
            (card_key,),
        ).fetchone()
        if row is None:
            raise LookupError(f"Card not found: {card_key}")
        return CardRecord(
            id=row["id"],
            library_id=row["library_id"],
            card_key=row["card_key"],
            french_word=row["french_word"],
            gender=row["gender"],
            initial_familiarity=int(row["initial_familiarity"]),
        )


class UserRepository:
    def __init__(self, connection: sqlite3.Connection) -> None:
        self.connection = connection

    def create(
        self,
        *,
        username: str,
        display_name: str,
        user_id: str | None = None,
    ) -> UserRecord:
        resolved_id = user_id or str(uuid4())
        self.connection.execute(
            "INSERT INTO users (id, username, display_name) VALUES (?, ?, ?)",
            (resolved_id, username, display_name),
        )
        self.connection.commit()
        return self.get_by_id(resolved_id)

    def get_by_id(self, user_id: str) -> UserRecord:
        row = self.connection.execute(
            """
            SELECT id, username, display_name, is_active, created_at, updated_at
            FROM users
            WHERE id = ?
            """,
            (user_id,),
        ).fetchone()
        if row is None:
            raise LookupError(f"User not found: {user_id}")
        return _user_from_row(row)

    def get_by_username(self, username: str) -> UserRecord | None:
        row = self.connection.execute(
            """
            SELECT id, username, display_name, is_active, created_at, updated_at
            FROM users
            WHERE username = ?
            """,
            (username,),
        ).fetchone()
        if row is None:
            return None
        return _user_from_row(row)

    def count_active_devices(self, user_id: str) -> int:
        row = self.connection.execute(
            """
            SELECT COUNT(*) AS count
            FROM devices
            WHERE user_id = ? AND is_active = 1
            """,
            (user_id,),
        ).fetchone()
        return int(row["count"])


class UserStateRepository:
    def __init__(self, connection: sqlite3.Connection) -> None:
        self.connection = connection

    def upsert_card_state(
        self,
        *,
        user_id: str,
        card_key: str,
        familiarity: int,
        mastered: bool = False,
        deleted: bool = False,
        state_id: str | None = None,
    ) -> UserCardStateRecord:
        resolved_id = state_id or str(uuid4())
        self.connection.execute(
            """
            INSERT INTO user_card_states (
                id,
                user_id,
                card_key,
                familiarity,
                mastered,
                deleted,
                updated_at
            )
            VALUES (?, ?, ?, ?, ?, ?, CURRENT_TIMESTAMP)
            ON CONFLICT(user_id, card_key) DO UPDATE SET
                familiarity = excluded.familiarity,
                mastered = excluded.mastered,
                deleted = excluded.deleted,
                updated_at = CURRENT_TIMESTAMP
            """,
            (
                resolved_id,
                user_id,
                card_key,
                familiarity,
                int(mastered),
                int(deleted),
            ),
        )
        self.connection.commit()
        return self.get_card_state(user_id=user_id, card_key=card_key)

    def get_card_state(self, *, user_id: str, card_key: str) -> UserCardStateRecord:
        row = self.connection.execute(
            """
            SELECT id, user_id, card_key, familiarity, mastered, deleted, updated_at
            FROM user_card_states
            WHERE user_id = ? AND card_key = ?
            """,
            (user_id, card_key),
        ).fetchone()
        if row is None:
            raise LookupError(f"User card state not found: {user_id}/{card_key}")
        return UserCardStateRecord(
            id=row["id"],
            user_id=row["user_id"],
            card_key=row["card_key"],
            familiarity=int(row["familiarity"]),
            mastered=bool(row["mastered"]),
            deleted=bool(row["deleted"]),
            updated_at=row["updated_at"],
        )


def _library_from_row(row: sqlite3.Row) -> LibraryRecord:
    return LibraryRecord(
        id=row["id"],
        name=row["name"],
        active_version_id=row["active_version_id"],
        created_at=row["created_at"],
        updated_at=row["updated_at"],
    )


def _user_from_row(row: sqlite3.Row) -> UserRecord:
    return UserRecord(
        id=row["id"],
        username=row["username"],
        display_name=row["display_name"],
        is_active=bool(row["is_active"]),
        created_at=row["created_at"],
        updated_at=row["updated_at"],
    )
