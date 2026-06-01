import { useCallback, useEffect, useState } from 'react'

import { adminJson } from '../../lib/apiClient'
import { redactSensitiveText } from '../../lib/http'
import { type RuntimeLimits } from '../../lib/runtimeLimits'

type DashboardResponse = {
  server: {
    status: string
    server_name: string
    version: string
    local_url: string
    lan_url: string | null
    manual_connection_url: string
    mdns_status: string
    mdns_enabled: boolean
    bind_warning: string | null
    runtime_limits: RuntimeLimits
  }
  library: {
    has_active_library: boolean
    library_version: string
    last_build_time: string | null
    group_count: number
    card_count: number
    media_count: number
    bundle_status: string
  }
  users: {
    user_count: number
    active_device_count: number
    active_device_limit: number
  }
  sync: {
    last_sync_time: string | null
  }
  validation: {
    latest_status: string
    error_count: number
    warning_count: number
    info_count: number
    latest_run_at: string | null
    recent_issues: Array<{
      severity: string
      issue_type: string
      message: string
      excel_file: string | null
      sheet_name: string | null
      row_number: number | null
      card_key: string | null
      field_name: string | null
      suggested_fix: string | null
    }>
  }
}

type LogsResponse = {
  server_log_path: string
  installer_log_directory: string
  entries: Array<{
    timestamp: string | null
    level: string
    source: string
    message: string
  }>
  installer_logs: Array<{
    file_name: string
    path: string
    size_bytes: number
    modified_at: string
  }>
}

type AsyncState<T> =
  | { status: 'loading'; data: null; error: '' }
  | { status: 'success'; data: T; error: '' }
  | { status: 'error'; data: null; error: string }

export function ServerDashboard() {
  const [state, setState] = useState<AsyncState<DashboardResponse>>({
    status: 'loading',
    data: null,
    error: ''
  })

  const loadDashboard = useCallback(async () => {
    setState({ status: 'loading', data: null, error: '' })
    try {
      const payload = await getJson<DashboardResponse>('/api/server/dashboard')
      if (!isDashboardResponse(payload)) {
        throw new Error('Dashboard response shape is invalid.')
      }
      setState({ status: 'success', data: payload, error: '' })
    } catch (error) {
      setState({
        status: 'error',
        data: null,
        error: error instanceof Error ? error.message : 'Dashboard status unavailable.'
      })
    }
  }, [])

  useEffect(() => {
    void loadDashboard()
  }, [loadDashboard])

  if (state.status === 'loading') {
    return <LoadingPanel label="Loading server dashboard" />
  }

  if (state.status === 'error') {
    return (
      <ErrorPanel
        actionLabel="Retry Dashboard"
        label={state.error}
        onRetry={() => {
          void loadDashboard()
        }}
      />
    )
  }

  const dashboard = state.data
  const metricItems = [
    {
      label: 'Groups',
      value: String(dashboard.library.group_count),
      note: dashboard.library.has_active_library ? 'Active library' : 'No active library'
    },
    {
      label: 'Cards',
      value: String(dashboard.library.card_count),
      note: dashboard.library.library_version
    },
    {
      label: 'Media',
      value: String(dashboard.library.media_count),
      note: dashboard.library.bundle_status
    },
    {
      label: 'Active devices',
      value: `${dashboard.users.active_device_count} / ${dashboard.users.active_device_limit}`,
      note: `${dashboard.users.user_count} users`
    }
  ]

  return (
    <section className="server-dashboard" aria-label="Server dashboard">
      <section className="metric-grid" aria-label="Server dashboard metrics">
        {metricItems.map((metric) => (
          <article className="metric-card" key={metric.label}>
            <span>{metric.label}</span>
            <strong>{metric.value}</strong>
            <small>{metric.note}</small>
          </article>
        ))}
      </section>

      <section className="workspace-grid dashboard-status-grid" aria-label="Server dashboard details">
        <div className="panel panel-large">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Runtime</p>
              <h3>Server Health</h3>
            </div>
            <span className={chipClass(dashboard.server.status === 'ok' ? 'success' : 'error')}>
              {dashboard.server.status}
            </span>
          </div>
          <dl className="fact-list">
            <FactRow label="Local URL" value={dashboard.server.local_url} />
            <FactRow label="LAN URL" value={dashboard.server.lan_url ?? 'Not available'} />
            <FactRow label="Manual URL" value={dashboard.server.manual_connection_url} />
            <FactRow label="mDNS" value={dashboard.server.mdns_status} />
            <FactRow label="Version" value={dashboard.server.version} />
            <FactRow label="Boundary" value={dashboard.server.bind_warning ?? 'Local boundary active'} />
            <FactRow
              label="Upload limits"
              value={`${dashboard.server.runtime_limits.max_upload_file_count} files / ${formatFileSize(dashboard.server.runtime_limits.max_upload_file_bytes)} each`}
            />
            <FactRow
              label="Archive limits"
              value={`${dashboard.server.runtime_limits.max_zip_entries} entries / ${formatFileSize(dashboard.server.runtime_limits.max_zip_uncompressed_bytes)} expanded`}
            />
            <FactRow
              label="Rate limits"
              value={`${dashboard.server.runtime_limits.rate_limit_admin_per_window} admin writes per ${dashboard.server.runtime_limits.rate_limit_window_seconds}s`}
            />
          </dl>
        </div>

        <aside className="panel" aria-label="Build and sync status">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Build / Sync</p>
              <h3>Current State</h3>
            </div>
          </div>
          <dl className="fact-list">
            <FactRow label="Library version" value={dashboard.library.library_version} />
            <FactRow label="Last build" value={formatDateTime(dashboard.library.last_build_time)} />
            <FactRow label="Last sync" value={formatDateTime(dashboard.sync.last_sync_time)} />
            <FactRow label="Validation" value={dashboard.validation.latest_status} />
            <FactRow
              label="Issues"
              value={`${dashboard.validation.error_count} errors / ${dashboard.validation.warning_count} warnings`}
            />
          </dl>
        </aside>
      </section>

      <ValidationIssuePanel dashboard={dashboard} />
    </section>
  )
}

export function ServerLogsWorkspace() {
  const [state, setState] = useState<AsyncState<LogsResponse>>({
    status: 'loading',
    data: null,
    error: ''
  })

  const loadLogs = useCallback(async () => {
    setState({ status: 'loading', data: null, error: '' })
    try {
      const payload = await getJson<LogsResponse>('/api/server/logs')
      if (!isLogsResponse(payload)) {
        throw new Error('Logs response shape is invalid.')
      }
      setState({ status: 'success', data: payload, error: '' })
    } catch (error) {
      setState({
        status: 'error',
        data: null,
        error: error instanceof Error ? error.message : 'Server logs unavailable.'
      })
    }
  }, [])

  useEffect(() => {
    void loadLogs()
  }, [loadLogs])

  if (state.status === 'loading') {
    return <LoadingPanel label="Loading server logs" />
  }

  if (state.status === 'error') {
    return (
      <ErrorPanel
        actionLabel="Retry Logs"
        label={state.error}
        onRetry={() => {
          void loadLogs()
        }}
      />
    )
  }

  const logs = state.data
  return (
    <section className="server-dashboard" aria-label="Server logs">
      <section className="workspace-grid dashboard-status-grid">
        <div className="panel panel-large">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Runtime logs</p>
              <h3>Recent Server Events</h3>
            </div>
            <span className="status-chip status-chip-info">{logs.entries.length} entries</span>
          </div>
          <p className="panel-note">{logs.server_log_path}</p>
          {logs.entries.length > 0 ? (
            <ol className="log-entry-list">
              {logs.entries.map((entry, index) => (
                <li className="log-entry" data-level={entry.level.toLowerCase()} key={`${entry.timestamp}-${index}`}>
                  <span className={chipClass(logTone(entry.level))}>{entry.level}</span>
                  <div>
                    <strong>{redactSensitiveText(entry.message)}</strong>
                    <small>
                      {formatDateTime(entry.timestamp)} / {entry.source}
                    </small>
                  </div>
                </li>
              ))}
            </ol>
          ) : (
            <EmptyState label="No runtime log entries yet" />
          )}
        </div>

        <aside className="panel" aria-label="Installer logs">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Installer logs</p>
              <h3>Setup Diagnostics</h3>
            </div>
          </div>
          <p className="panel-note">{logs.installer_log_directory}</p>
          {logs.installer_logs.length > 0 ? (
            <dl className="fact-list installer-log-list">
              {logs.installer_logs.map((log) => (
                <div key={log.path}>
                  <dt>{log.file_name}</dt>
                  <dd>
                    {formatFileSize(log.size_bytes)} / {formatDateTime(log.modified_at)}
                  </dd>
                </div>
              ))}
            </dl>
          ) : (
            <EmptyState label="No installer logs" />
          )}
        </aside>
      </section>
    </section>
  )
}

function ValidationIssuePanel({ dashboard }: { dashboard: DashboardResponse }) {
  const issues = dashboard.validation.recent_issues
  return (
    <section className="panel" aria-label="Recent validation issues">
      <div className="panel-header">
        <div>
          <p className="eyebrow">Validation</p>
          <h3>Recent Issues</h3>
        </div>
        <span className={chipClass(dashboard.validation.error_count > 0 ? 'error' : 'success')}>
          {dashboard.validation.latest_status}
        </span>
      </div>
      {issues.length > 0 ? (
        <div className="table-wrap">
          <table>
            <caption className="sr-only">Recent validation issue list</caption>
            <thead>
              <tr>
                <th scope="col">Severity</th>
                <th scope="col">Issue</th>
                <th scope="col">Source</th>
                <th scope="col">Fix</th>
              </tr>
            </thead>
            <tbody>
              {issues.map((issue, index) => (
                <tr key={`${issue.issue_type}-${issue.card_key}-${issue.row_number}-${index}`}>
                  <td>
                    <span className={chipClass(issue.severity)}>{issue.severity}</span>
                  </td>
                  <th scope="row">
                    {issue.issue_type}
                    <span className="issue-message">{issue.message}</span>
                  </th>
                  <td>{sourceLabel(issue.excel_file, issue.sheet_name, issue.row_number)}</td>
                  <td>{issue.suggested_fix ?? '-'}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <EmptyState label="No validation issues" />
      )}
    </section>
  )
}

function FactRow({ label, value }: { label: string; value: string }) {
  return (
    <div>
      <dt>{label}</dt>
      <dd>{value}</dd>
    </div>
  )
}

function LoadingPanel({ label }: { label: string }) {
  return (
    <section className="panel loading-panel" aria-busy="true">
      {label}
    </section>
  )
}

function ErrorPanel({
  actionLabel,
  label,
  onRetry
}: {
  actionLabel: string
  label: string
  onRetry: () => void
}) {
  return (
    <section className="panel error-panel" role="alert">
      <strong>{label}</strong>
      <button className="secondary-action" onClick={onRetry} type="button">
        {actionLabel}
      </button>
    </section>
  )
}

function EmptyState({ label }: { label: string }) {
  return <div className="empty-state">{label}</div>
}

async function getJson<T>(url: string): Promise<T> {
  return adminJson<T>(url)
}

function isDashboardResponse(value: DashboardResponse): value is DashboardResponse {
  return Boolean(value?.server && value.library && value.users && value.sync && value.validation)
}

function isLogsResponse(value: LogsResponse): value is LogsResponse {
  return Boolean(value?.server_log_path && Array.isArray(value.entries) && Array.isArray(value.installer_logs))
}

function chipClass(tone: string) {
  if (tone === 'error' || tone === 'failed' || tone === 'ERROR') {
    return 'status-chip status-chip-error'
  }
  if (tone === 'warning' || tone === 'partial' || tone === 'WARNING') {
    return 'status-chip status-chip-warning'
  }
  if (tone === 'success' || tone === 'passed' || tone === 'ok' || tone === 'INFO') {
    return 'status-chip status-chip-success'
  }
  return 'status-chip status-chip-info'
}

function logTone(level: string) {
  if (level === 'ERROR' || level === 'CRITICAL') {
    return 'error'
  }
  if (level === 'WARNING') {
    return 'warning'
  }
  return 'success'
}

function sourceLabel(
  excelFile: string | null,
  sheetName: string | null,
  rowNumber: number | null
) {
  if (!excelFile && !sheetName && rowNumber === null) {
    return '-'
  }
  return `${excelFile ?? '-'} / ${sheetName ?? '-'} / Row ${rowNumber ?? '-'}`
}

function formatDateTime(value: string | null) {
  if (!value) {
    return 'Not available'
  }
  const parsed = new Date(value)
  if (Number.isNaN(parsed.getTime())) {
    return value
  }
  return parsed.toLocaleString([], {
    month: 'short',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit'
  })
}

function formatFileSize(bytes: number) {
  if (bytes < 1024) {
    return `${bytes} B`
  }
  if (bytes < 1024 * 1024) {
    return `${(bytes / 1024).toFixed(1)} KB`
  }
  return `${(bytes / (1024 * 1024)).toFixed(1)} MB`
}
