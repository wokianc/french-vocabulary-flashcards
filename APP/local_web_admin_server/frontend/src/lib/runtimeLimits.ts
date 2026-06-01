export type RuntimeLimits = {
  max_upload_file_count: number
  max_upload_file_bytes: number
  max_zip_entries: number
  max_zip_uncompressed_bytes: number
  max_zip_compression_ratio: number
  max_backup_restore_bytes: number
  rate_limit_window_seconds: number
  rate_limit_auth_per_window: number
  rate_limit_admin_per_window: number
  rate_limit_sync_per_window: number
  rate_limit_max_buckets: number
}

export const DEFAULT_RUNTIME_LIMITS: RuntimeLimits = {
  max_upload_file_count: 50,
  max_upload_file_bytes: 200 * 1024 * 1024,
  max_zip_entries: 5000,
  max_zip_uncompressed_bytes: 1024 * 1024 * 1024,
  max_zip_compression_ratio: 200,
  max_backup_restore_bytes: 1024 * 1024 * 1024,
  rate_limit_window_seconds: 60,
  rate_limit_auth_per_window: 120,
  rate_limit_admin_per_window: 240,
  rate_limit_sync_per_window: 600,
  rate_limit_max_buckets: 10000
}

export function effectiveRuntimeLimits(limits?: RuntimeLimits | null): RuntimeLimits {
  return limits ?? DEFAULT_RUNTIME_LIMITS
}

export function validateImportFiles(
  files: File[],
  limits: RuntimeLimits
): string | null {
  if (files.length > limits.max_upload_file_count) {
    return `Select ${limits.max_upload_file_count} files or fewer.`
  }

  const oversized = files.find((file) => file.size > limits.max_upload_file_bytes)
  if (oversized) {
    return `${oversized.name} is ${formatFileSize(oversized.size)}; maximum upload file size is ${formatFileSize(limits.max_upload_file_bytes)}.`
  }

  return null
}

export function validateBackupFile(
  file: File,
  limits: RuntimeLimits
): string | null {
  if (file.size > limits.max_backup_restore_bytes) {
    return `${file.name} is ${formatFileSize(file.size)}; maximum backup restore size is ${formatFileSize(limits.max_backup_restore_bytes)}.`
  }
  return null
}

export function formatFileSize(bytes: number): string {
  if (bytes < 1024) {
    return `${bytes} B`
  }
  if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1)} KB`
  }
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}
