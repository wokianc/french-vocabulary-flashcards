CREATE INDEX IF NOT EXISTS idx_user_card_states_user_updated
    ON user_card_states(user_id, updated_at);

CREATE INDEX IF NOT EXISTS idx_user_group_removals_user_updated
    ON user_group_removals(user_id, updated_at);

CREATE INDEX IF NOT EXISTS idx_user_element_visibility_user_updated
    ON user_element_visibility_states(user_id, updated_at);

CREATE INDEX IF NOT EXISTS idx_user_image_states_user_updated
    ON user_image_states(user_id, updated_at);

CREATE INDEX IF NOT EXISTS idx_user_text_overrides_user_updated
    ON user_text_overrides(user_id, updated_at);

CREATE INDEX IF NOT EXISTS idx_sync_events_user_entity_updated
    ON sync_events(user_id, entity_type, entity_key, updated_at);
