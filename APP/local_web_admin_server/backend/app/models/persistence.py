from __future__ import annotations

from dataclasses import dataclass


@dataclass(frozen=True)
class LibraryRecord:
    id: str
    name: str
    active_version_id: str | None
    created_at: str
    updated_at: str


@dataclass(frozen=True)
class CardRecord:
    id: str
    library_id: str
    card_key: str
    french_word: str
    gender: str
    initial_familiarity: int


@dataclass(frozen=True)
class UserRecord:
    id: str
    username: str
    display_name: str
    is_active: bool
    created_at: str
    updated_at: str


@dataclass(frozen=True)
class UserCardStateRecord:
    id: str
    user_id: str
    card_key: str
    familiarity: int
    mastered: bool
    deleted: bool
    updated_at: str
