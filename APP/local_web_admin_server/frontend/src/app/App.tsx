import { type ChangeEvent, useCallback, useEffect, useMemo, useState } from 'react'

import { BackupWorkspace } from '../features/backups/BackupWorkspace'
import { ServerDashboard, ServerLogsWorkspace } from '../features/dashboard/ServerDashboard'
import { ImportPlanBuilder } from '../features/import-plans/ImportPlanBuilder'
import { ImportPlanManager } from '../features/import-plans/ImportPlanManager'
import { type SourceSheet } from '../features/import-plans/importPlanModel'
import { UserDeviceManagement } from '../features/users/UserDeviceManagement'
import { ValidationWorkspace } from '../features/validation/ValidationWorkspace'
import { adminForm, publicJson } from '../lib/apiClient'
import {
  type RuntimeLimits,
  effectiveRuntimeLimits,
  formatFileSize,
  validateImportFiles
} from '../lib/runtimeLimits'

type SectionId =
  | 'dashboard'
  | 'import-library'
  | 'import-plans'
  | 'validation'
  | 'users'
  | 'devices'
  | 'backups'
  | 'settings'
  | 'logs'

type WorkspaceSection = {
  id: SectionId
  label: string
  eyebrow: string
  title: string
  summary: string
}

type ServerHealth = {
  status: string
  server_name: string
  version: string
  library_version: string
  time: string
  data_dir: string
  api_base_path: string
  local_url: string
  lan_url: string | null
  mdns_status: string
  security_boundary?: SecurityBoundary
  runtime_limits?: RuntimeLimits
}

type SecurityBoundary = {
  network_scope: string
  admin_access: string
  mobile_api_access: string
  public_internet: string
  cors_allowed_origins: string[]
  cors_rejected_origins: string[]
  security_headers: string[]
  warnings: string[]
}

type UploadStatus = 'idle' | 'loading' | 'success' | 'error'

type SheetSummary = {
  sheet_name: string
  row_count: number
  media_reference_count: number
  card_key_references: Array<{
    card_key: string
    source_row_number: number
  }>
}

type MediaReference = {
  media_type: string
  media_filename: string
  source_excel_file: string
  source_sheet_name: string
  source_row_number: number
  field_name: string
  card_key: string | null
}

type ExcelFileSummary = {
  file_name: string
  stored_path: string | null
  sheets: SheetSummary[]
  error: string | null
}

type ExcelUploadResponse = {
  upload_batch_id: string
  files: ExcelFileSummary[]
  total_files: number
  total_sheets: number
  total_rows: number
  media_references: MediaReference[]
}

type ResourceAssetSummary = {
  file_name: string
  relative_path: string
  stored_path: string
  media_type: string
  source_type: string
  size_bytes: number
  sha256: string
}

type ValidationIssue = {
  severity: string
  issue_type: string
  message: string
  excel_file: string | null
  sheet_name: string | null
  row_number: number | null
  card_key: string | null
  field_name: string | null
  media_filename: string
  suggested_fix: string
}

type ResourceUploadResponse = {
  upload_batch_id: string
  assets: ResourceAssetSummary[]
  ignored_files: string[]
  invalid_media_errors: ValidationIssue[]
  missing_media_warnings: ValidationIssue[]
  unreferenced_media_infos: ValidationIssue[]
  image_count: number
  audio_count: number
  zip_count: number
}

const workspaceSections: WorkspaceSection[] = [
  {
    id: 'dashboard',
    label: 'Dashboard',
    eyebrow: 'Server overview',
    title: 'Operations Dashboard',
    summary: 'Current local server, library, and mobile access status.'
  },
  {
    id: 'import-library',
    label: 'Import Library',
    eyebrow: 'Source intake',
    title: 'Import Library Workspace',
    summary: 'Excel workbooks, resource folders, and ZIP packages.'
  },
  {
    id: 'import-plans',
    label: 'Import Plans',
    eyebrow: 'Group mapping',
    title: 'Import Plans Workspace',
    summary: 'Saved source-sheet to mobile-group mapping plans.'
  },
  {
    id: 'validation',
    label: 'Validation',
    eyebrow: 'Quality gate',
    title: 'Validation Workspace',
    summary: 'Blocking errors, warnings, and source-row locations.'
  },
  {
    id: 'users',
    label: 'Users',
    eyebrow: 'Accounts',
    title: 'User Management',
    summary: 'Local accounts, registration policy, and password resets.'
  },
  {
    id: 'devices',
    label: 'Devices',
    eyebrow: 'Mobile sessions',
    title: 'Device Management',
    summary: 'Active devices, session expiry, and force logout controls.'
  },
  {
    id: 'backups',
    label: 'Backups',
    eyebrow: 'Data protection',
    title: 'Backup and Restore',
    summary: 'Runtime data directory, backup archives, and confirmed restore.'
  },
  {
    id: 'settings',
    label: 'Settings',
    eyebrow: 'Server policy',
    title: 'Server Settings',
    summary: 'Local network, registration, backup, and build policy.'
  },
  {
    id: 'logs',
    label: 'Logs',
    eyebrow: 'Diagnostics',
    title: 'Server Logs',
    summary: 'Recent server, installer, validation, and sync events.'
  }
]

const readinessRows = [
  {
    area: 'Admin shell',
    state: 'Ready',
    detail: 'W05 layout, navigation, status bar'
  },
  {
    area: 'Backend health',
    state: 'Available',
    detail: 'GET /api/health'
  },
  {
    area: 'Library build',
    state: 'Pending',
    detail: 'Waiting for W06-W12'
  },
  {
    area: 'Mobile sync',
    state: 'Pending',
    detail: 'Waiting for W13-W14'
  }
] as const

const directoryInputProps = {
  directory: '',
  webkitdirectory: ''
} as {
  directory: string
  webkitdirectory: string
}

export function App() {
  const [activeSectionId, setActiveSectionId] = useState<SectionId>('dashboard')
  const [health, setHealth] = useState<ServerHealth | null>(null)
  const [healthError, setHealthError] = useState('')
  const [isRefreshing, setIsRefreshing] = useState(false)
  const [lastCheckedAt, setLastCheckedAt] = useState('Not checked')
  const [excelUpload, setExcelUpload] = useState<ExcelUploadResponse | null>(null)
  const [resourceUpload, setResourceUpload] = useState<ResourceUploadResponse | null>(null)
  const [excelStatus, setExcelStatus] = useState<UploadStatus>('idle')
  const [resourceStatus, setResourceStatus] = useState<UploadStatus>('idle')
  const [excelError, setExcelError] = useState<string | null>(null)
  const [resourceError, setResourceError] = useState<string | null>(null)

  const activeSection =
    workspaceSections.find((section) => section.id === activeSectionId) ??
    workspaceSections[0]

  const refreshHealth = useCallback(async () => {
    setIsRefreshing(true)
    setHealthError('')

    try {
      const payload = await publicJson<ServerHealth>('/api/health')
      setHealth(payload)
      setLastCheckedAt(formatTime(payload.time))
    } catch {
      setHealth(null)
      setHealthError('Health check unavailable')
      setLastCheckedAt(formatTime(new Date().toISOString()))
    } finally {
      setIsRefreshing(false)
    }
  }, [])

  useEffect(() => {
    void refreshHealth()
  }, [refreshHealth])

  const statusItems = useMemo(
    () => {
      const connectionUrl =
        health?.lan_url ?? health?.local_url ?? (healthError ? 'Unavailable' : 'Checking')

      return [
        {
          label: 'Server status',
          value: health?.status === 'ok' ? 'Ready' : healthError || 'Checking',
          tone: health?.status === 'ok' ? 'success' : healthError ? 'error' : 'neutral'
        },
        {
          label: 'LAN URL',
          value: connectionUrl,
          tone: healthError ? 'error' : 'neutral'
        },
        {
          label: 'Library version',
          value: health?.library_version ?? 'not_built',
          tone: health?.library_version && health.library_version !== 'not_built' ? 'success' : 'warning'
        }
      ] as const
    },
    [health, healthError]
  )

  const importMetricItems = useMemo(
    () => [
      {
        label: 'Excel files',
        value: String(excelUpload?.total_files ?? 0),
        note: excelStatus === 'loading' ? 'Uploading' : 'Selected workbooks'
      },
      {
        label: 'Source sheets',
        value: String(excelUpload?.total_sheets ?? 0),
        note: `${excelUpload?.total_rows ?? 0} source rows`
      },
      {
        label: 'Media assets',
        value: String(resourceUpload?.assets.length ?? 0),
        note: `${resourceUpload?.image_count ?? 0} images / ${resourceUpload?.audio_count ?? 0} audio`
      },
      {
        label: 'Resource issues',
        value: String(resourceIssueCount(resourceUpload)),
        note: 'Invalid, missing, and unreferenced'
      }
    ],
    [excelStatus, excelUpload, resourceUpload]
  )
  const isUserDeviceWorkspace = activeSectionId === 'users' || activeSectionId === 'devices'
  const runtimeLimits = effectiveRuntimeLimits(health?.runtime_limits)

  const uploadExcelFiles = useCallback(async (files: FileList | null) => {
    const selectedFiles = Array.from(files ?? [])
    if (selectedFiles.length === 0) {
      return
    }
    const preflightError = validateImportFiles(selectedFiles, runtimeLimits)
    if (preflightError) {
      setExcelStatus('error')
      setExcelError(preflightError)
      return
    }

    const formData = new FormData()
    selectedFiles.forEach((file) => formData.append('files', file, file.name))
    setExcelStatus('loading')
    setExcelError(null)

    try {
      const result = await adminForm<ExcelUploadResponse>('/api/import/excel-files', formData)
      setExcelUpload(result)
      setResourceUpload(null)
      setExcelStatus('success')
    } catch (error) {
      setExcelStatus('error')
      setExcelError(error instanceof Error ? error.message : 'Excel upload failed.')
    }
  }, [runtimeLimits])

  const uploadResourceFiles = useCallback(
    async (files: FileList | null) => {
      const selectedFiles = Array.from(files ?? [])
      if (selectedFiles.length === 0) {
        return
      }
      const preflightError = validateImportFiles(selectedFiles, runtimeLimits)
      if (preflightError) {
        setResourceStatus('error')
        setResourceError(preflightError)
        return
      }

      const formData = new FormData()
      selectedFiles.forEach((file) => {
        const relativePath = (file as File & { webkitRelativePath?: string }).webkitRelativePath
        formData.append('files', file, relativePath || file.name)
      })
      formData.append(
        'expected_media_references_json',
        JSON.stringify(excelUpload?.media_references ?? [])
      )
      setResourceStatus('loading')
      setResourceError(null)

      try {
        const result = await adminForm<ResourceUploadResponse>('/api/import/resources', formData)
        setResourceUpload(result)
        setResourceStatus('success')
      } catch (error) {
        setResourceStatus('error')
        setResourceError(error instanceof Error ? error.message : 'Resource upload failed.')
      }
    },
    [excelUpload, runtimeLimits]
  )

  const clearUploads = useCallback(() => {
    setExcelUpload(null)
    setResourceUpload(null)
    setExcelStatus('idle')
    setResourceStatus('idle')
    setExcelError(null)
    setResourceError(null)
  }, [])

  return (
    <div className="admin-shell">
      <aside className="sidebar" aria-label="Primary admin navigation">
        <div className="brand">
          <span className="brand-mark" aria-hidden="true">
            FR
          </span>
          <div>
            <span className="brand-name">French Vocabulary</span>
            <span className="brand-subtitle">Local Admin</span>
          </div>
        </div>

        <nav className="nav-list" aria-label="Admin sections">
          {workspaceSections.map((section) => (
            <button
              aria-current={section.id === activeSectionId ? 'page' : undefined}
              className="nav-item"
              key={section.id}
              onClick={() => setActiveSectionId(section.id)}
              type="button"
            >
              {section.label}
            </button>
          ))}
        </nav>

        <div className="sidebar-footer" aria-label="Local server boundary">
          <span>Local-only server</span>
          <strong>LAN access controlled by session auth</strong>
        </div>
      </aside>

      <main className="workspace" aria-label="Admin workspace">
        <header className="topbar">
          <div className="topbar-title">
            <p className="eyebrow">French Vocabulary Local Server</p>
            <h1>{activeSection.title}</h1>
          </div>

          <dl className="top-status" aria-label="Server status summary" aria-busy={isRefreshing}>
            {statusItems.map((item) => (
              <div className="top-status-item" data-tone={item.tone} key={item.label}>
                <dt>{item.label}</dt>
                <dd>{item.value}</dd>
              </div>
            ))}
          </dl>
        </header>

        <section className="page-heading" aria-labelledby="workspace-title">
          <div>
            <p className="eyebrow">{activeSection.eyebrow}</p>
            <h2 id="workspace-title">{activeSection.label}</h2>
            <p>{activeSection.summary}</p>
          </div>
          <div className="action-row" aria-label="Workspace actions">
            <a className="secondary-action" href="/docs">
              Open API Docs
            </a>
            {health?.library_version && health.library_version !== 'not_built' ? (
              <a className="secondary-action" download href="/api/library/final-library.xlsx">
                Export Final Library Excel
              </a>
            ) : null}
            <button
              className="primary-action"
              disabled={isRefreshing}
              onClick={() => {
                void refreshHealth()
              }}
              type="button"
            >
              {isRefreshing ? 'Refreshing' : 'Refresh Status'}
            </button>
            {activeSectionId === 'import-library' ? (
              <button className="secondary-action" onClick={clearUploads} type="button">
                Clear Uploads
              </button>
            ) : null}
            <span className="refresh-note" role="status">
              Last checked: {lastCheckedAt}
            </span>
          </div>
        </section>

        {activeSectionId === 'import-library' ? (
          <section className="metric-grid" aria-label="Library status">
            {importMetricItems.map((metric) => (
              <article className="metric-card" key={metric.label}>
                <span>{metric.label}</span>
                <strong>{metric.value}</strong>
                <small>{metric.note}</small>
              </article>
            ))}
          </section>
        ) : null}

        {activeSectionId === 'dashboard' ? (
          <ServerDashboard />
        ) : activeSectionId === 'logs' ? (
          <ServerLogsWorkspace />
        ) : activeSectionId === 'import-library' ? (
          <ImportLibraryWorkspace
            excelError={excelError}
            excelStatus={excelStatus}
            excelUpload={excelUpload}
            onExcelFilesSelected={uploadExcelFiles}
            onResourceFilesSelected={uploadResourceFiles}
            resourceError={resourceError}
            resourceStatus={resourceStatus}
            resourceUpload={resourceUpload}
            runtimeLimits={runtimeLimits}
          />
        ) : activeSectionId === 'validation' ? (
          <ValidationWorkspace onBuildComplete={refreshHealth} />
        ) : activeSectionId === 'import-plans' ? (
          <ImportPlanManager />
        ) : activeSectionId === 'backups' ? (
          <BackupWorkspace runtimeLimits={health?.runtime_limits} />
        ) : activeSectionId === 'settings' ? (
          <SettingsWorkspace health={health} />
        ) : isUserDeviceWorkspace ? (
          <UserDeviceManagement view={activeSectionId} />
        ) : (
          <section className="workspace-grid" aria-label="Dashboard details">
          <div className="panel panel-large">
            <div className="panel-header">
              <div>
                <p className="eyebrow">Readiness</p>
                <h3>Module Status</h3>
              </div>
              <span className="status-chip status-chip-warning">Build pending</span>
            </div>

            <div className="table-wrap">
              <table>
                <caption className="sr-only">Web admin module readiness</caption>
                <thead>
                  <tr>
                    <th scope="col">Area</th>
                    <th scope="col">State</th>
                    <th scope="col">Detail</th>
                  </tr>
                </thead>
                <tbody>
                  {readinessRows.map((row) => (
                    <tr key={row.area}>
                      <th scope="row">{row.area}</th>
                      <td>
                        <span
                          className={
                            row.state === 'Pending'
                              ? 'status-chip status-chip-warning'
                              : 'status-chip status-chip-success'
                          }
                        >
                          {row.state}
                        </span>
                      </td>
                      <td>{row.detail}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>

          <aside className="panel" aria-label="Server facts">
            <div className="panel-header">
              <div>
                <p className="eyebrow">Runtime</p>
                <h3>Server Facts</h3>
              </div>
            </div>
            <dl className="fact-list">
              <div>
                <dt>Backend</dt>
                <dd>FastAPI</dd>
              </div>
              <div>
                <dt>Frontend</dt>
                <dd>React + Vite</dd>
              </div>
              <div>
                <dt>Data directory</dt>
                <dd>{health?.data_dir ?? '%LOCALAPPDATA%'}</dd>
              </div>
              <div>
                <dt>Boundary</dt>
                <dd>Local/LAN only</dd>
              </div>
            </dl>
          </aside>
          </section>
        )}
      </main>
    </div>
  )
}

function SettingsWorkspace({ health }: { health: ServerHealth | null }) {
  const securityBoundary = health?.security_boundary
  const warnings = securityBoundary?.warnings ?? []
  const runtimeLimits = effectiveRuntimeLimits(health?.runtime_limits)

  return (
    <section className="workspace-grid" aria-label="Server security settings">
      <div className="panel panel-large">
        <div className="panel-header">
          <div>
            <p className="eyebrow">W20 boundary</p>
            <h3>Security Rules</h3>
          </div>
          <span className="status-chip status-chip-success">Local/LAN only</span>
        </div>
        <dl className="fact-list">
          <div>
            <dt>Network scope</dt>
            <dd>{formatPolicyValue(securityBoundary?.network_scope ?? 'local_lan_only')}</dd>
          </div>
          <div>
            <dt>Admin access</dt>
            <dd>
              {formatPolicyValue(
                securityBoundary?.admin_access ?? 'localhost_only_until_admin_login'
              )}
            </dd>
          </div>
          <div>
            <dt>Mobile API</dt>
            <dd>
              {formatPolicyValue(
                securityBoundary?.mobile_api_access ?? 'lan_allowed_with_bearer_session'
              )}
            </dd>
          </div>
          <div>
            <dt>Public internet</dt>
            <dd>{formatPolicyValue(securityBoundary?.public_internet ?? 'disabled')}</dd>
          </div>
          <div>
            <dt>Security headers</dt>
            <dd>{securityBoundary?.security_headers.join(', ') ?? 'Checking'}</dd>
          </div>
        </dl>
      </div>

      <aside className="panel" aria-label="CORS and warnings">
        <div className="panel-header">
          <div>
            <p className="eyebrow">Browser boundary</p>
            <h3>CORS Policy</h3>
          </div>
          <span className="status-chip status-chip-warning">Restricted</span>
        </div>
        <dl className="fact-list">
          <div>
            <dt>Allowed origins</dt>
            <dd>{formatList(securityBoundary?.cors_allowed_origins)}</dd>
          </div>
          <div>
            <dt>Rejected origins</dt>
            <dd>{formatList(securityBoundary?.cors_rejected_origins)}</dd>
          </div>
          <div>
            <dt>Warnings</dt>
            <dd>{warnings.length > 0 ? warnings.join(' ') : 'No active warnings'}</dd>
          </div>
        </dl>
      </aside>

      <aside className="panel" aria-label="Runtime limits">
        <div className="panel-header">
          <div>
            <p className="eyebrow">Runtime policy</p>
            <h3>Active Limits</h3>
          </div>
          <span className="status-chip status-chip-info">Configured</span>
        </div>
        <dl className="fact-list">
          <div>
            <dt>Upload</dt>
            <dd>
              {runtimeLimits.max_upload_file_count} files /{' '}
              {formatFileSize(runtimeLimits.max_upload_file_bytes)} each
            </dd>
          </div>
          <div>
            <dt>ZIP archive</dt>
            <dd>
              {runtimeLimits.max_zip_entries} entries /{' '}
              {formatFileSize(runtimeLimits.max_zip_uncompressed_bytes)} expanded
            </dd>
          </div>
          <div>
            <dt>ZIP ratio</dt>
            <dd>{runtimeLimits.max_zip_compression_ratio}:1</dd>
          </div>
          <div>
            <dt>Backup restore</dt>
            <dd>{formatFileSize(runtimeLimits.max_backup_restore_bytes)}</dd>
          </div>
          <div>
            <dt>Rate buckets</dt>
            <dd>{runtimeLimits.rate_limit_max_buckets}</dd>
          </div>
        </dl>
      </aside>
    </section>
  )
}

function ImportLibraryWorkspace({
  excelError,
  excelStatus,
  excelUpload,
  onExcelFilesSelected,
  onResourceFilesSelected,
  resourceError,
  resourceStatus,
  resourceUpload,
  runtimeLimits
}: {
  excelError: string | null
  excelStatus: UploadStatus
  excelUpload: ExcelUploadResponse | null
  onExcelFilesSelected: (files: FileList | null) => void
  onResourceFilesSelected: (files: FileList | null) => void
  resourceError: string | null
  resourceStatus: UploadStatus
  resourceUpload: ResourceUploadResponse | null
  runtimeLimits: RuntimeLimits
}) {
  const mediaIssues = resourceUpload ? resourceIssues(resourceUpload) : []
  const sourceSheets = useMemo(() => sourceSheetsFromUpload(excelUpload), [excelUpload])

  return (
    <section className="import-workspace" aria-label="Import library intake">
      <div className="upload-grid">
        <UploadField
          accept=".xlsx,.xlsm"
          label="Excel workbooks"
          multiple
          onChange={(event) => onExcelFilesSelected(event.currentTarget.files)}
          status={excelStatus}
        />
        <UploadField
          label="Resource folder"
          multiple
          onChange={(event) => onResourceFilesSelected(event.currentTarget.files)}
          status={resourceStatus}
          directory
        />
        <UploadField
          accept=".zip"
          label="Resource ZIP"
          multiple
          onChange={(event) => onResourceFilesSelected(event.currentTarget.files)}
          status={resourceStatus}
        />
      </div>

      <StatusMessage error={excelError} status={excelStatus} successText="Excel files parsed" />
      <StatusMessage
        error={resourceError}
        status={resourceStatus}
        successText="Resources scanned"
      />

      <div className="workspace-grid import-results-grid">
        <section className="panel panel-large">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Workbooks</p>
              <h3>Source Sheets</h3>
            </div>
            <span className="status-chip status-chip-success">
              {excelUpload?.total_sheets ?? 0} sheets
            </span>
          </div>
          {excelUpload ? <ExcelResultsTable upload={excelUpload} /> : <EmptyState label="No Excel files" />}
        </section>

        <section className="panel">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Resources</p>
              <h3>Media Scan</h3>
            </div>
            <span className="status-chip status-chip-warning">
              {resourceIssueCount(resourceUpload)} issues
            </span>
          </div>
          {resourceUpload ? (
            <ResourceSummary upload={resourceUpload} />
          ) : (
            <EmptyState label="No resources" />
          )}
        </section>
      </div>

      <ImportPlanBuilder
        key={excelUpload?.upload_batch_id ?? 'empty-import-plan'}
        sourceSheets={sourceSheets}
      />

      <section className="panel">
        <div className="panel-header">
          <div>
            <p className="eyebrow">Media matching</p>
            <h3>Resource Issues</h3>
          </div>
        </div>
        {mediaIssues.length > 0 ? (
          <ResourceIssuesTable issues={mediaIssues} />
        ) : (
          <EmptyState label="No resource issues" />
        )}
      </section>
      <p className="helper-text">
        Upload limit: {runtimeLimits.max_upload_file_count} files,{' '}
        {formatFileSize(runtimeLimits.max_upload_file_bytes)} per file. ZIP archives are
        checked server-side for {runtimeLimits.max_zip_entries} entries and{' '}
        {formatFileSize(runtimeLimits.max_zip_uncompressed_bytes)} uncompressed content.
      </p>
    </section>
  )
}

function sourceSheetsFromUpload(upload: ExcelUploadResponse | null): SourceSheet[] {
  if (!upload) {
    return []
  }

  return upload.files.flatMap((file, fileIndex) =>
    file.sheets.map((sheet, sheetIndex) => ({
      id: `${file.stored_path ?? file.file_name}-${fileIndex}-${sheet.sheet_name}-${sheetIndex}`,
      excelFile: file.file_name,
      storedPath: file.stored_path,
      sheetName: sheet.sheet_name,
      rowCount: sheet.row_count,
      mediaReferenceCount: sheet.media_reference_count,
      validationStatus: file.error ? 'error' : 'parsed',
      cardKeyReferences: sheet.card_key_references.map((reference) => ({
        cardKey: reference.card_key,
        sourceRowNumber: reference.source_row_number
      }))
    }))
  )
}

function UploadField({
  accept,
  directory = false,
  label,
  multiple,
  onChange,
  status
}: {
  accept?: string
  directory?: boolean
  label: string
  multiple?: boolean
  onChange: (event: ChangeEvent<HTMLInputElement>) => void
  status: UploadStatus
}) {
  return (
    <label className="upload-field">
      <span>{label}</span>
      <input
        {...(directory ? directoryInputProps : {})}
        accept={accept}
        aria-label={label}
        disabled={status === 'loading'}
        multiple={multiple}
        onChange={(event) => {
          onChange(event)
          event.currentTarget.value = ''
        }}
        type="file"
      />
      <small>{status === 'loading' ? 'Uploading' : 'Ready'}</small>
    </label>
  )
}

function StatusMessage({
  error,
  status,
  successText
}: {
  error: string | null
  status: UploadStatus
  successText: string
}) {
  if (status === 'idle') {
    return null
  }

  if (status === 'error') {
    return (
      <div className="status-message status-message-error" role="alert">
        {error ?? 'Upload failed.'}
      </div>
    )
  }

  return (
    <div className="status-message" role="status">
      {status === 'loading' ? 'Upload in progress' : successText}
    </div>
  )
}

function ExcelResultsTable({ upload }: { upload: ExcelUploadResponse }) {
  const rows = upload.files.reduce<
    Array<{
      file: ExcelFileSummary
      fileIndex: number
      isFirstFileRow: boolean
      rowSpan: number
      sheet: SheetSummary | null
    }>
  >(
    (accumulator, file, fileIndex) => {
      const rowSpan = Math.max(file.sheets.length, 1)
      if (file.sheets.length === 0) {
        accumulator.push({
          file,
          fileIndex,
          isFirstFileRow: true,
          rowSpan,
          sheet: null
        })
        return accumulator
      }

      file.sheets.forEach((sheet, sheetIndex) => {
        accumulator.push({
          file,
          fileIndex,
          isFirstFileRow: sheetIndex === 0,
          rowSpan,
          sheet
        })
      })
      return accumulator
    },
    []
  )

  return (
    <div className="table-wrap">
      <table>
        <caption className="sr-only">Uploaded Excel source sheets</caption>
        <thead>
          <tr>
            <th scope="col">Workbook</th>
            <th scope="col">Sheet</th>
            <th scope="col">Rows</th>
            <th scope="col">Media refs</th>
            <th scope="col">Status</th>
          </tr>
        </thead>
        <tbody>
          {rows.map(({ file, fileIndex, isFirstFileRow, rowSpan, sheet }) => (
            <tr key={`${fileIndex}-${sheet?.sheet_name ?? 'error'}`}>
              {isFirstFileRow ? (
                <th rowSpan={rowSpan} scope="row">
                  {file.file_name}
                </th>
              ) : null}
              <td>{sheet?.sheet_name ?? '-'}</td>
              <td>{sheet?.row_count ?? 0}</td>
              <td>{sheet?.media_reference_count ?? 0}</td>
              <td>
                <span
                  className={
                    file.error
                      ? 'status-chip status-chip-error'
                      : 'status-chip status-chip-success'
                  }
                >
                  {file.error ?? 'Parsed'}
                </span>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function ResourceSummary({ upload }: { upload: ResourceUploadResponse }) {
  return (
    <dl className="fact-list">
      <div>
        <dt>Images</dt>
        <dd>{upload.image_count}</dd>
      </div>
      <div>
        <dt>Audio</dt>
        <dd>{upload.audio_count}</dd>
      </div>
      <div>
        <dt>ZIP files</dt>
        <dd>{upload.zip_count}</dd>
      </div>
      <div>
        <dt>Ignored</dt>
        <dd>{upload.ignored_files.length}</dd>
      </div>
      <div>
        <dt>Invalid refs</dt>
        <dd>{upload.invalid_media_errors.length}</dd>
      </div>
      <div>
        <dt>Unreferenced</dt>
        <dd>{upload.unreferenced_media_infos.length}</dd>
      </div>
    </dl>
  )
}

function ResourceIssuesTable({ issues }: { issues: ValidationIssue[] }) {
  return (
    <div className="table-wrap">
      <table>
        <caption className="sr-only">Media resource issue details</caption>
        <thead>
          <tr>
            <th scope="col">Severity</th>
            <th scope="col">File</th>
            <th scope="col">Sheet</th>
            <th scope="col">Row</th>
            <th scope="col">Column</th>
            <th scope="col">Media</th>
          </tr>
        </thead>
        <tbody>
          {issues.map((issue, index) => (
            <tr
              key={`${issue.severity}-${issue.excel_file}-${issue.row_number}-${issue.field_name}-${issue.media_filename}-${index}`}
            >
              <td>
                <span className={`status-chip status-chip-${issue.severity}`}>
                  {issue.severity}
                </span>
              </td>
              <th scope="row">{issue.excel_file ?? '-'}</th>
              <td>{issue.sheet_name ?? '-'}</td>
              <td>{issue.row_number ?? '-'}</td>
              <td>{issue.field_name ?? '-'}</td>
              <td>{issue.media_filename}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function resourceIssueCount(upload: ResourceUploadResponse | null) {
  if (!upload) {
    return 0
  }

  return resourceIssues(upload).length
}

function resourceIssues(upload: ResourceUploadResponse) {
  return [
    ...upload.invalid_media_errors,
    ...upload.missing_media_warnings,
    ...upload.unreferenced_media_infos
  ]
}

function EmptyState({ label }: { label: string }) {
  return <div className="empty-state">{label}</div>
}

function formatTime(value: string) {
  const parsed = new Date(value)
  if (Number.isNaN(parsed.getTime())) {
    return value
  }

  return parsed.toLocaleTimeString([], {
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit'
  })
}

function formatPolicyValue(value: string) {
  return value
    .split('_')
    .filter(Boolean)
    .map((part) => part[0].toUpperCase() + part.slice(1))
    .join(' ')
}

function formatList(values: string[] | undefined) {
  if (!values || values.length === 0) {
    return 'None'
  }
  return values.join(', ')
}
