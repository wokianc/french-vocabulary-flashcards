PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS libraries (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    active_version_id TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS source_excel_files (
    id TEXT PRIMARY KEY,
    library_id TEXT NOT NULL,
    file_name TEXT NOT NULL,
    original_path TEXT,
    sha256 TEXT,
    size_bytes INTEGER NOT NULL DEFAULT 0 CHECK (size_bytes >= 0),
    imported_at TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (library_id) REFERENCES libraries(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS source_sheets (
    id TEXT PRIMARY KEY,
    source_excel_file_id TEXT NOT NULL,
    sheet_name TEXT NOT NULL,
    row_count INTEGER NOT NULL DEFAULT 0 CHECK (row_count >= 0),
    parsed_at TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (source_excel_file_id) REFERENCES source_excel_files(id) ON DELETE CASCADE,
    UNIQUE (source_excel_file_id, sheet_name)
);

CREATE TABLE IF NOT EXISTS mobile_groups (
    id TEXT PRIMARY KEY,
    library_id TEXT NOT NULL,
    name TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (library_id) REFERENCES libraries(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS mobile_group_sources (
    id TEXT PRIMARY KEY,
    mobile_group_id TEXT NOT NULL,
    source_sheet_id TEXT NOT NULL,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (mobile_group_id) REFERENCES mobile_groups(id) ON DELETE CASCADE,
    FOREIGN KEY (source_sheet_id) REFERENCES source_sheets(id) ON DELETE CASCADE,
    UNIQUE (mobile_group_id, source_sheet_id)
);

CREATE TABLE IF NOT EXISTS cards (
    id TEXT PRIMARY KEY,
    library_id TEXT NOT NULL,
    card_key TEXT NOT NULL UNIQUE,
    word_type TEXT NOT NULL DEFAULT 'noun' CHECK (word_type = 'noun'),
    french_word TEXT NOT NULL,
    zh_translation TEXT,
    en_translation TEXT,
    concept_explanation TEXT,
    initial_familiarity INTEGER NOT NULL DEFAULT 0 CHECK (initial_familiarity BETWEEN 0 AND 10),
    source_excel_file TEXT,
    source_sheet_name TEXT,
    source_row_number INTEGER,
    is_archived INTEGER NOT NULL DEFAULT 0 CHECK (is_archived IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (library_id) REFERENCES libraries(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS noun_details (
    card_key TEXT PRIMARY KEY,
    gender TEXT NOT NULL CHECK (gender IN ('m', 'f', 'mf')),
    masc_singular TEXT NOT NULL DEFAULT '0',
    masc_plural TEXT NOT NULL DEFAULT '0',
    fem_singular TEXT NOT NULL DEFAULT '0',
    fem_plural TEXT NOT NULL DEFAULT '0',
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS examples (
    id TEXT PRIMARY KEY,
    card_key TEXT NOT NULL,
    example_index INTEGER NOT NULL CHECK (example_index IN (1, 2)),
    fr_text TEXT,
    zh_text TEXT,
    en_text TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    UNIQUE (card_key, example_index)
);

CREATE TABLE IF NOT EXISTS media_assets (
    id TEXT PRIMARY KEY,
    card_key TEXT,
    asset_type TEXT NOT NULL CHECK (asset_type IN ('image', 'audio')),
    asset_role TEXT NOT NULL,
    asset_index INTEGER NOT NULL DEFAULT 0 CHECK (asset_index >= 0),
    original_filename TEXT NOT NULL,
    relative_path TEXT,
    sha256 TEXT,
    mime_type TEXT,
    size_bytes INTEGER NOT NULL DEFAULT 0 CHECK (size_bytes >= 0),
    is_missing INTEGER NOT NULL DEFAULT 0 CHECK (is_missing IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    UNIQUE (card_key, asset_role, asset_index)
);

CREATE TABLE IF NOT EXISTS card_group_memberships (
    id TEXT PRIMARY KEY,
    mobile_group_id TEXT NOT NULL,
    card_key TEXT NOT NULL,
    source_sheet_id TEXT,
    source_row_number INTEGER,
    sort_order INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (mobile_group_id) REFERENCES mobile_groups(id) ON DELETE CASCADE,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    FOREIGN KEY (source_sheet_id) REFERENCES source_sheets(id) ON DELETE SET NULL,
    UNIQUE (mobile_group_id, card_key)
);

CREATE TABLE IF NOT EXISTS library_versions (
    id TEXT PRIMARY KEY,
    library_id TEXT NOT NULL,
    version TEXT NOT NULL,
    manifest_json TEXT NOT NULL DEFAULT '{}',
    bundle_path TEXT,
    bundle_sha256 TEXT,
    group_count INTEGER NOT NULL DEFAULT 0 CHECK (group_count >= 0),
    card_count INTEGER NOT NULL DEFAULT 0 CHECK (card_count >= 0),
    asset_count INTEGER NOT NULL DEFAULT 0 CHECK (asset_count >= 0),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (library_id) REFERENCES libraries(id) ON DELETE CASCADE,
    UNIQUE (library_id, version)
);

CREATE TABLE IF NOT EXISTS import_plans (
    id TEXT PRIMARY KEY,
    plan_name TEXT NOT NULL,
    plan_json TEXT NOT NULL DEFAULT '{}',
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS validation_runs (
    id TEXT PRIMARY KEY,
    import_plan_id TEXT,
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'running', 'passed', 'failed')),
    error_count INTEGER NOT NULL DEFAULT 0 CHECK (error_count >= 0),
    warning_count INTEGER NOT NULL DEFAULT 0 CHECK (warning_count >= 0),
    info_count INTEGER NOT NULL DEFAULT 0 CHECK (info_count >= 0),
    started_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TEXT,
    FOREIGN KEY (import_plan_id) REFERENCES import_plans(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS validation_issues (
    id TEXT PRIMARY KEY,
    validation_run_id TEXT NOT NULL,
    severity TEXT NOT NULL CHECK (severity IN ('error', 'warning', 'info')),
    issue_type TEXT NOT NULL,
    message TEXT NOT NULL,
    excel_file TEXT,
    sheet_name TEXT,
    row_number INTEGER,
    card_key TEXT,
    field_name TEXT,
    suggested_fix TEXT,
    group_id TEXT,
    group_name TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (validation_run_id) REFERENCES validation_runs(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS users (
    id TEXT PRIMARY KEY,
    username TEXT NOT NULL UNIQUE COLLATE NOCASE,
    display_name TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1))
);

CREATE TABLE IF NOT EXISTS user_passwords (
    user_id TEXT PRIMARY KEY,
    password_hash TEXT NOT NULL,
    password_salt TEXT NOT NULL,
    password_algorithm TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS devices (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    device_id TEXT NOT NULL,
    device_name TEXT NOT NULL,
    platform TEXT NOT NULL,
    is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    last_seen_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    UNIQUE (user_id, device_id)
);

CREATE TABLE IF NOT EXISTS user_sessions (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    device_record_id TEXT NOT NULL,
    session_token_hash TEXT NOT NULL UNIQUE,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TEXT NOT NULL,
    revoked_at TEXT,
    last_seen_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (device_record_id) REFERENCES devices(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS user_card_states (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    card_key TEXT NOT NULL,
    familiarity INTEGER NOT NULL DEFAULT 0 CHECK (familiarity BETWEEN 0 AND 10),
    mastered INTEGER NOT NULL DEFAULT 0 CHECK (mastered IN (0, 1)),
    deleted INTEGER NOT NULL DEFAULT 0 CHECK (deleted IN (0, 1)),
    last_studied_at TEXT,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    UNIQUE (user_id, card_key)
);

CREATE TABLE IF NOT EXISTS user_group_removals (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    mobile_group_id TEXT NOT NULL,
    card_key TEXT NOT NULL,
    removed_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (mobile_group_id) REFERENCES mobile_groups(id) ON DELETE CASCADE,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    UNIQUE (user_id, mobile_group_id, card_key)
);

CREATE TABLE IF NOT EXISTS user_element_visibility_states (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    card_key TEXT NOT NULL,
    element_key TEXT NOT NULL,
    is_visible INTEGER NOT NULL DEFAULT 1 CHECK (is_visible IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    UNIQUE (user_id, card_key, element_key)
);

CREATE TABLE IF NOT EXISTS user_image_states (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    card_key TEXT NOT NULL,
    active_image_index INTEGER NOT NULL DEFAULT 1 CHECK (active_image_index BETWEEN 1 AND 4),
    is_hidden INTEGER NOT NULL DEFAULT 0 CHECK (is_hidden IN (0, 1)),
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    UNIQUE (user_id, card_key)
);

CREATE TABLE IF NOT EXISTS user_text_overrides (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    card_key TEXT NOT NULL,
    field_key TEXT NOT NULL,
    override_text TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (card_key) REFERENCES cards(card_key) ON DELETE CASCADE,
    UNIQUE (user_id, card_key, field_key)
);

CREATE TABLE IF NOT EXISTS sync_events (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    device_record_id TEXT,
    entity_type TEXT NOT NULL,
    entity_key TEXT NOT NULL,
    operation TEXT NOT NULL CHECK (operation IN ('upsert', 'delete', 'remove')),
    payload_json TEXT NOT NULL DEFAULT '{}',
    updated_at TEXT NOT NULL,
    created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    FOREIGN KEY (device_record_id) REFERENCES devices(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS sync_logs (
    id TEXT PRIMARY KEY,
    user_id TEXT,
    device_record_id TEXT,
    direction TEXT NOT NULL CHECK (direction IN ('push', 'pull', 'full')),
    status TEXT NOT NULL CHECK (status IN ('success', 'failed', 'partial')),
    accepted_count INTEGER NOT NULL DEFAULT 0 CHECK (accepted_count >= 0),
    rejected_count INTEGER NOT NULL DEFAULT 0 CHECK (rejected_count >= 0),
    error_message TEXT,
    started_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
    finished_at TEXT,
    FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE SET NULL,
    FOREIGN KEY (device_record_id) REFERENCES devices(id) ON DELETE SET NULL
);

CREATE TABLE IF NOT EXISTS server_settings (
    key TEXT PRIMARY KEY,
    value TEXT NOT NULL,
    value_type TEXT NOT NULL DEFAULT 'string',
    updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO server_settings (key, value, value_type)
VALUES
    ('allow_mobile_registration', 'true', 'boolean'),
    ('active_library_id', '', 'string');

CREATE INDEX IF NOT EXISTS idx_source_excel_files_library ON source_excel_files(library_id);
CREATE INDEX IF NOT EXISTS idx_source_sheets_file ON source_sheets(source_excel_file_id);
CREATE INDEX IF NOT EXISTS idx_mobile_groups_library_order ON mobile_groups(library_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_mobile_group_sources_group_order ON mobile_group_sources(mobile_group_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_cards_library ON cards(library_id);
CREATE INDEX IF NOT EXISTS idx_cards_card_key ON cards(card_key);
CREATE INDEX IF NOT EXISTS idx_media_assets_card_type ON media_assets(card_key, asset_type);
CREATE INDEX IF NOT EXISTS idx_card_group_memberships_card ON card_group_memberships(card_key);
CREATE INDEX IF NOT EXISTS idx_card_group_memberships_group_order ON card_group_memberships(mobile_group_id, sort_order);
CREATE INDEX IF NOT EXISTS idx_library_versions_library_created ON library_versions(library_id, created_at);
CREATE INDEX IF NOT EXISTS idx_validation_issues_run_severity ON validation_issues(validation_run_id, severity);
CREATE INDEX IF NOT EXISTS idx_validation_issues_card_key ON validation_issues(card_key);
CREATE INDEX IF NOT EXISTS idx_devices_user_active ON devices(user_id, is_active);
CREATE INDEX IF NOT EXISTS idx_sessions_user_device ON user_sessions(user_id, device_record_id);
CREATE INDEX IF NOT EXISTS idx_sessions_expires ON user_sessions(expires_at, revoked_at);
CREATE INDEX IF NOT EXISTS idx_user_card_states_user ON user_card_states(user_id);
CREATE INDEX IF NOT EXISTS idx_user_card_states_card ON user_card_states(card_key);
CREATE INDEX IF NOT EXISTS idx_user_group_removals_user_card ON user_group_removals(user_id, card_key);
CREATE INDEX IF NOT EXISTS idx_user_text_overrides_user_card ON user_text_overrides(user_id, card_key);
CREATE INDEX IF NOT EXISTS idx_sync_events_user_updated ON sync_events(user_id, updated_at);
CREATE INDEX IF NOT EXISTS idx_sync_logs_user_started ON sync_logs(user_id, started_at);
