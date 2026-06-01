import { adminForm, adminJson } from '../../lib/apiClient'

export type BackupInfo = {
  file_name: string
  file_path: string
  size_bytes: number
  created_at: string
  download_url: string
}

export type BackupStatus = {
  data_dir: string
  database_path: string
  backup_dir: string
  restore_confirmation: string
  max_restore_upload_bytes: number
  restorable_roots: string[]
  backups: BackupInfo[]
}

export type BackupCreateResponse = {
  status: string
  backup: BackupInfo
}

export type BackupRestoreResponse = {
  status: string
  restored_paths: string[]
}

export async function fetchBackupStatus(): Promise<BackupStatus> {
  return adminJson<BackupStatus>('/api/backups/status')
}

export async function createBackup(): Promise<BackupCreateResponse> {
  return adminJson<BackupCreateResponse>('/api/backups', { method: 'POST' })
}

export async function restoreBackup(
  backupFile: File,
  confirmation: string
): Promise<BackupRestoreResponse> {
  const formData = new FormData()
  formData.append('confirmation', confirmation)
  formData.append('backup_file', backupFile, backupFile.name)

  return adminForm<BackupRestoreResponse>('/api/backups/restore', formData)
}
