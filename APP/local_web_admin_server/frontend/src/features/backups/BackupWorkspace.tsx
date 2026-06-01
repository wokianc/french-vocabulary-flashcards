import { type ChangeEvent, useCallback, useEffect, useState } from 'react'

import {
  type BackupInfo,
  type BackupStatus,
  createBackup as requestCreateBackup,
  fetchBackupStatus,
  restoreBackup as requestRestoreBackup
} from './backupApi'
import {
  type RuntimeLimits,
  effectiveRuntimeLimits,
  validateBackupFile
} from '../../lib/runtimeLimits'

type RequestState = 'loading' | 'success' | 'error'

export function BackupWorkspace({ runtimeLimits }: { runtimeLimits?: RuntimeLimits | null }) {
  const [status, setStatus] = useState<BackupStatus | null>(null)
  const [requestState, setRequestState] = useState<RequestState>('loading')
  const [notice, setNotice] = useState('Loading backup status')
  const [error, setError] = useState('')
  const [backupFile, setBackupFile] = useState<File | null>(null)
  const [confirmation, setConfirmation] = useState('')

  const loadStatus = useCallback(async () => {
    setRequestState('loading')
    setError('')
    try {
      const nextStatus = await fetchBackupStatus()
      setStatus(nextStatus)
      setNotice('Backup status loaded')
      setRequestState('success')
    } catch (loadError) {
      setError(errorMessage(loadError, 'Backup status could not be loaded.'))
      setRequestState('error')
    }
  }, [])

  useEffect(() => {
    void loadStatus()
  }, [loadStatus])

  const createBackup = async () => {
    await runAction(async () => {
      const created = await requestCreateBackup()
      setStatus((current) =>
        current
          ? {
              ...current,
              backups: [created.backup, ...current.backups]
            }
          : current
      )
      setNotice('Backup created.')
    }, 'Backup could not be created.')
  }

  const restoreBackup = async () => {
    if (!backupFile || !status) {
      return
    }

    await runAction(async () => {
      const restored = await requestRestoreBackup(backupFile, confirmation)
      setNotice(
        restored.restored_paths.length
          ? 'Backup restored.'
          : 'Backup restored with no listed paths.'
      )
      setBackupFile(null)
      setConfirmation('')
    }, 'Backup could not be restored.')
  }

  const runAction = async (action: () => Promise<void>, fallbackMessage: string) => {
    setRequestState('loading')
    setError('')
    try {
      await action()
      setRequestState('success')
    } catch (actionError) {
      setError(errorMessage(actionError, fallbackMessage))
      setRequestState('error')
    }
  }

  const restoreReady =
    requestState !== 'loading' &&
    Boolean(backupFile) &&
    Boolean(status) &&
    confirmation === status?.restore_confirmation

  const selectBackupFile = (event: ChangeEvent<HTMLInputElement>) => {
    const selectedFile = event.currentTarget.files?.[0] ?? null
    event.currentTarget.value = ''
    if (!selectedFile) {
      setBackupFile(null)
      return
    }

    const validationError = validateBackupFile(
      selectedFile,
      backupRuntimeLimits(runtimeLimits, status)
    )
    if (validationError) {
      setBackupFile(null)
      setError(validationError)
      setRequestState('error')
      return
    }

    setBackupFile(selectedFile)
    setError('')
    setNotice('Backup file selected.')
    if (status) {
      setRequestState('success')
    }
  }

  return (
    <section aria-busy={requestState === 'loading'} aria-label="Backup and restore">
      <div className="workspace-grid">
        <section className="panel panel-large">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Local data protection</p>
              <h3>Local Backup Status</h3>
            </div>
            <button
              className="primary-action"
              disabled={requestState === 'loading'}
              onClick={() => {
                void createBackup()
              }}
              type="button"
            >
              Create Backup
            </button>
          </div>

          <StatusStrip error={error} requestState={requestState} text={notice} />

          {status ? (
            <>
              <dl className="fact-list">
                <div>
                  <dt>Data directory</dt>
                  <dd>{status.data_dir}</dd>
                </div>
                <div>
                  <dt>Database</dt>
                  <dd>{status.database_path}</dd>
                </div>
                <div>
                  <dt>Backup directory</dt>
                  <dd>{status.backup_dir}</dd>
                </div>
                <div>
                  <dt>Restore upload limit</dt>
                  <dd>{formatBytes(status.max_restore_upload_bytes)}</dd>
                </div>
              </dl>

              {status.backups.length ? (
                <BackupTable backups={status.backups} />
              ) : (
                <div className="empty-state">No backups yet</div>
              )}
            </>
          ) : null}
        </section>

        <aside className="panel" aria-label="Restore backup">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Restore</p>
              <h3>Restore Backup</h3>
            </div>
          </div>
          <label className="upload-field compact-upload">
            <span>Backup ZIP file</span>
            <input
              accept=".zip,application/zip"
              aria-label="Backup ZIP file"
              disabled={requestState === 'loading'}
              onChange={selectBackupFile}
              type="file"
            />
            <small>{backupFile?.name ?? 'No file selected'}</small>
          </label>
          <label className="form-field">
            <span>Restore confirmation</span>
            <input
              aria-label="Restore confirmation"
              onChange={(event) => setConfirmation(event.currentTarget.value)}
              value={confirmation}
            />
          </label>
          <button
            className="primary-action"
            disabled={!restoreReady}
            onClick={() => {
              void restoreBackup()
            }}
            type="button"
          >
            Restore Backup
          </button>
        </aside>
      </div>
    </section>
  )
}

function BackupTable({ backups }: { backups: BackupInfo[] }) {
  return (
    <div className="table-wrap">
      <table>
        <caption className="sr-only">Available backup files</caption>
        <thead>
          <tr>
            <th scope="col">Backup</th>
            <th scope="col">Size</th>
            <th scope="col">Created</th>
            <th scope="col">Actions</th>
          </tr>
        </thead>
        <tbody>
          {backups.map((backup) => (
            <tr key={backup.file_name}>
              <th scope="row">{backup.file_name}</th>
              <td>{formatBytes(backup.size_bytes)}</td>
              <td>{formatDateTime(backup.created_at)}</td>
              <td>
                <a className="mini-action" download href={backup.download_url}>
                  Download backup
                </a>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function StatusStrip({
  error,
  requestState,
  text
}: {
  error: string
  requestState: RequestState
  text: string
}) {
  if (requestState === 'error') {
    return (
      <div className="status-message status-message-error" role="alert">
        {error}
      </div>
    )
  }

  return (
    <div className="status-message" role="status">
      {requestState === 'loading' ? 'Working' : text}
    </div>
  )
}

function errorMessage(error: unknown, fallback: string): string {
  return error instanceof Error && error.message ? error.message : fallback
}

function backupRuntimeLimits(
  runtimeLimits: RuntimeLimits | null | undefined,
  status: BackupStatus | null
): RuntimeLimits {
  const limits = effectiveRuntimeLimits(runtimeLimits)
  const statusRestoreLimit = status?.max_restore_upload_bytes
  return {
    ...limits,
    max_backup_restore_bytes:
      statusRestoreLimit === undefined
        ? limits.max_backup_restore_bytes
        : Math.min(statusRestoreLimit, limits.max_backup_restore_bytes)
  }
}

function formatBytes(value: number): string {
  if (value < 1024) {
    return `${value} B`
  }
  return `${(value / 1024).toFixed(1)} KB`
}

function formatDateTime(value: string): string {
  const parsed = new Date(value)
  if (Number.isNaN(parsed.getTime())) {
    return value
  }
  return parsed.toLocaleString([], {
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit'
  })
}
