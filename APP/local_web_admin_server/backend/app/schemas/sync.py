from __future__ import annotations

from typing import Annotated

from pydantic import BaseModel, ConfigDict, Field, model_validator


Timestamp = Annotated[str, Field(min_length=1, max_length=64)]


class UserCardStateChange(BaseModel):
    card_key: str
    familiarity: int = Field(ge=0, le=100)
    is_mastered: bool | None = None
    mastered: bool | None = None
    is_deleted_global: bool | None = None
    deleted: bool | None = None
    last_studied_at: str | None = None
    updated_at: Timestamp


class UserDeletedCardChange(BaseModel):
    card_key: str
    is_deleted_global: bool = True
    deleted: bool | None = None
    updated_at: Timestamp

    @model_validator(mode="after")
    def normalize_deleted_alias(self) -> "UserDeletedCardChange":
        if self.deleted is not None:
            self.is_deleted_global = self.deleted
        return self


class UserElementVisibilityChange(BaseModel):
    card_key: str
    element_key: str
    is_visible: bool
    updated_at: Timestamp


class UserImageStateChange(BaseModel):
    card_key: str
    current_image_index: int | None = Field(default=None, ge=1, le=100)
    active_image_index: int | None = Field(default=None, ge=1, le=100)
    is_hidden: bool = False
    updated_at: Timestamp


class UserTextOverrideChange(BaseModel):
    card_key: str
    field_key: str
    override_text: str | None = None
    updated_at: Timestamp


class UserGroupRemovedCardChange(BaseModel):
    group_id: str | None = None
    mobile_group_id: str | None = None
    card_key: str
    is_removed: bool = True
    removed: bool | None = None
    updated_at: Timestamp

    @model_validator(mode="after")
    def normalize_removed_alias(self) -> "UserGroupRemovedCardChange":
        if self.removed is not None:
            self.is_removed = self.removed
        if self.group_id is None and self.mobile_group_id is not None:
            self.group_id = self.mobile_group_id
        if self.mobile_group_id is None and self.group_id is not None:
            self.mobile_group_id = self.group_id
        return self


class SyncChanges(BaseModel):
    model_config = ConfigDict(extra="forbid")

    user_card_state: list[UserCardStateChange] = Field(default_factory=list)
    user_deleted_cards: list[UserDeletedCardChange] = Field(default_factory=list)
    user_element_visibility: list[UserElementVisibilityChange] = Field(default_factory=list)
    user_image_state: list[UserImageStateChange] = Field(default_factory=list)
    user_text_overrides: list[UserTextOverrideChange] = Field(default_factory=list)
    user_group_removed_cards: list[UserGroupRemovedCardChange] = Field(default_factory=list)


class SyncPushRequest(BaseModel):
    device_id: str | None = None
    last_sync_at: str | None = None
    changes: SyncChanges = Field(default_factory=SyncChanges)


class SyncFullRequest(SyncPushRequest):
    since: str | None = None


class RejectedSyncChangeResponse(BaseModel):
    entity_type: str
    entity_key: str
    reason: str


class SyncPushResponse(BaseModel):
    accepted_count: int
    rejected_count: int
    ignored_count: int
    server_time: str
    session_expires_at: str
    rejected_changes: list[RejectedSyncChangeResponse] = Field(default_factory=list)
    rejections: list[RejectedSyncChangeResponse] = Field(default_factory=list)

    @model_validator(mode="after")
    def mirror_rejection_alias(self) -> "SyncPushResponse":
        if not self.rejections:
            self.rejections = list(self.rejected_changes)
        if not self.rejected_changes:
            self.rejected_changes = list(self.rejections)
        return self


class SyncPullResponse(BaseModel):
    server_time: str
    session_expires_at: str
    changes: SyncChanges


class SyncFullResponse(BaseModel):
    push: SyncPushResponse
    pull: SyncPullResponse
