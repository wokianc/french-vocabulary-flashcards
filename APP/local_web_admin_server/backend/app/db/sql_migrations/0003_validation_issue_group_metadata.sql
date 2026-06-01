-- W10 validation reports need validation_issues.group_id/group_name metadata.
-- The current 0001 baseline already includes these columns, and legacy databases
-- are repaired by _ensure_legacy_table_compatibility before SQL migrations run.
-- Keep this migration as an explicit schema history marker without re-adding
-- columns that may already exist.
SELECT 1;
