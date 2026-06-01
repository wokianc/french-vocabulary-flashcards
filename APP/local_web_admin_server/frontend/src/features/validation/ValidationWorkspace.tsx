import { useCallback, useEffect, useMemo, useState } from 'react'

import {
  buildLibrary,
  getValidationReport,
  hasLibraryBuildRequest,
  type DuplicateCardKeyGroup,
  type LibraryBuildResponse,
  type ValidationIssue,
  type ValidationReport,
  type ValidationSeverity
} from './validationApi'

type RequestState = 'loading' | 'success' | 'error'
type BuildState = 'idle' | 'building' | 'success' | 'error'
type BuildSource = 'import-plan' | 'report-request'
type ValidationWorkspaceProps = {
  onBuildComplete?: () => void | Promise<void>
}

const ALL = 'all'

export function ValidationWorkspace({ onBuildComplete }: ValidationWorkspaceProps = {}) {
  const [report, setReport] = useState<ValidationReport | null>(null)
  const [requestState, setRequestState] = useState<RequestState>('loading')
  const [error, setError] = useState('')
  const [severity, setSeverity] = useState<ValidationSeverity | typeof ALL>(ALL)
  const [excelFile, setExcelFile] = useState(ALL)
  const [sheetName, setSheetName] = useState(ALL)
  const [cardKeySearch, setCardKeySearch] = useState('')
  const [buildState, setBuildState] = useState<BuildState>('idle')
  const [buildError, setBuildError] = useState('')
  const [buildResult, setBuildResult] = useState<LibraryBuildResponse | null>(null)
  const [buildSource, setBuildSource] = useState<BuildSource>('import-plan')

  const loadReport = useCallback(async () => {
    setRequestState('loading')
    setError('')
    setBuildState('idle')
    setBuildError('')
    setBuildResult(null)
    try {
      const nextReport = await getValidationReport()
      setReport(nextReport)
      setRequestState('success')
    } catch (loadError) {
      setError(loadError instanceof Error ? loadError.message : 'Validation report could not load.')
      setRequestState('error')
    }
  }, [])

  useEffect(() => {
    void loadReport()
  }, [loadReport])

  const handleBuildLibrary = useCallback(async () => {
    if (!report?.summary.build_allowed || buildState === 'building') {
      return
    }
    const buildRequestAvailable = hasLibraryBuildRequest(report)
    const buildSourceToUse = resolveBuildSource(
      buildSource,
      Boolean(report.import_plan_id),
      buildRequestAvailable
    )

    setBuildState('building')
    setBuildError('')
    setBuildResult(null)
    try {
      const nextResult = await buildLibrary(report, buildSourceToUse)
      setBuildResult(nextResult)
      setBuildState('success')
      await onBuildComplete?.()
    } catch (buildFailure) {
      setBuildError(
        buildFailure instanceof Error ? buildFailure.message : 'Library build failed.'
      )
      setBuildState('error')
    }
  }, [buildSource, buildState, onBuildComplete, report])

  const filteredIssues = useMemo(() => {
    const normalizedCardKey = cardKeySearch.trim().toLowerCase()
    return (report?.issues ?? []).filter((issue) => {
      const matchesSeverity = severity === ALL || issue.severity === severity
      const matchesExcel = excelFile === ALL || issue.excel_file === excelFile
      const matchesSheet = sheetName === ALL || issue.sheet_name === sheetName
      const matchesCardKey =
        normalizedCardKey === '' ||
        (issue.card_key ?? '').toLowerCase().includes(normalizedCardKey)
      return matchesSeverity && matchesExcel && matchesSheet && matchesCardKey
    })
  }, [cardKeySearch, excelFile, report, severity, sheetName])

  const visibleDuplicateGroups = useMemo(
    () => filterDuplicateGroups(report?.duplicate_card_keys ?? [], filteredIssues),
    [filteredIssues, report]
  )
  const hasActiveFilters =
    severity !== ALL || excelFile !== ALL || sheetName !== ALL || cardKeySearch.trim() !== ''
  const exportHref = useMemo(() => buildCsvDataUri(filteredIssues), [filteredIssues])
  const noReportYet = report?.validation_run_id === null
  const buildRequestAvailable = report ? hasLibraryBuildRequest(report) : false
  const importPlanBuildAvailable = Boolean(report?.import_plan_id)
  const buildSourceAvailable = buildRequestAvailable || importPlanBuildAvailable
  const effectiveBuildSource = resolveBuildSource(
    buildSource,
    importPlanBuildAvailable,
    buildRequestAvailable
  )
  const selectedBuildSourceAvailable =
    effectiveBuildSource === 'import-plan' ? importPlanBuildAvailable : buildRequestAvailable
  const buildDisabled =
    !report?.summary.build_allowed || !selectedBuildSourceAvailable || buildState === 'building'

  useEffect(() => {
    if (!importPlanBuildAvailable && buildRequestAvailable) {
      setBuildSource('report-request')
    }
    if (importPlanBuildAvailable && buildSource === 'report-request' && !buildRequestAvailable) {
      setBuildSource('import-plan')
    }
  }, [buildRequestAvailable, buildSource, importPlanBuildAvailable])

  if (requestState === 'error') {
    return (
      <section className="validation-workspace" aria-label="Validation report">
        <div className="status-message status-message-error" role="alert">
          {error}
        </div>
        <button
          className="secondary-action"
          onClick={() => {
            void loadReport()
          }}
          type="button"
        >
          Retry
        </button>
      </section>
    )
  }

  return (
    <section
      aria-busy={requestState === 'loading'}
      aria-label="Validation report"
      className="validation-workspace"
    >
      <div className="validation-summary-grid">
        <ValidationSummaryCard label="Errors" tone="error" value={report?.summary.error_count ?? 0} />
        <ValidationSummaryCard
          label="Warnings"
          tone="warning"
          value={report?.summary.warning_count ?? 0}
        />
        <ValidationSummaryCard label="Info" tone="neutral" value={report?.summary.info_count ?? 0} />
        <ValidationSummaryCard
          label="Build gate"
          tone={report?.summary.build_allowed ? 'success' : 'error'}
          value={report?.summary.build_allowed ? 'Allowed' : 'Blocked'}
        />
      </div>

      <section className="panel validation-controls-panel">
        <div className="panel-header">
          <div>
            <p className="eyebrow">Filters</p>
            <h3>Validation Report</h3>
          </div>
          <div className="editor-actions">
            <button
              className="secondary-action"
              disabled={requestState === 'loading' || buildState === 'building'}
              onClick={() => {
                void loadReport()
              }}
              type="button"
            >
              Refresh Report
            </button>
            <a
              className="secondary-action"
              download="validation-report.csv"
              href={exportHref}
            >
              Export Report
            </a>
            <button
              className="secondary-action"
              disabled={!hasActiveFilters || requestState === 'loading'}
              onClick={() => {
                setSeverity(ALL)
                setExcelFile(ALL)
                setSheetName(ALL)
                setCardKeySearch('')
              }}
              type="button"
            >
              Clear filters
            </button>
            <select
              aria-label="Build source"
              disabled={buildState === 'building'}
              onChange={(event) => setBuildSource(event.currentTarget.value as BuildSource)}
              value={effectiveBuildSource}
            >
              <option disabled={!importPlanBuildAvailable} value="import-plan">
                Saved import plan
              </option>
              <option disabled={!buildRequestAvailable} value="report-request">
                Validation payload
              </option>
            </select>
            <button
              className="primary-action"
              disabled={buildDisabled}
              onClick={() => {
                void handleBuildLibrary()
              }}
              type="button"
            >
              {buildState === 'building' ? 'Building' : 'Build Library'}
            </button>
          </div>
        </div>

        {report?.summary.build_allowed && !buildSourceAvailable ? (
          <div className="status-message" role="status">
            Build source is not available for this validation run.
          </div>
        ) : null}
        {report?.summary.build_allowed && buildSourceAvailable && !selectedBuildSourceAvailable ? (
          <div className="status-message" role="status">
            Selected build source is not available for this validation run.
          </div>
        ) : null}
        {buildState === 'building' ? (
          <div className="status-message" role="status">
            Building library bundle...
          </div>
        ) : null}
        {buildState === 'success' && buildResult ? (
          <div className="status-message status-message-success" role="status">
            Library built: {buildResult.version} - {buildResult.manifest.card_count} cards
            <a download href={buildResult.manifest.bundle_url}>
              Download Bundle
            </a>
          </div>
        ) : null}
        {buildState === 'error' ? (
          <div className="status-message status-message-error" role="alert">
            {buildError}
          </div>
        ) : null}

        {noReportYet ? (
          <div className="status-message" role="status">
            No validation run yet.
          </div>
        ) : null}

        <div className="validation-filter-grid">
          <label className="form-field">
            <span>Severity</span>
            <select
              aria-label="Severity"
              onChange={(event) => setSeverity(event.currentTarget.value as ValidationSeverity | typeof ALL)}
              value={severity}
            >
              <option value={ALL}>All severities</option>
              {report?.available_filters.severities.map((item) => (
                <option key={item} value={item}>
                  {item}
                </option>
              ))}
            </select>
          </label>

          <label className="form-field">
            <span>Excel file</span>
            <select
              aria-label="Excel file"
              onChange={(event) => setExcelFile(event.currentTarget.value)}
              value={excelFile}
            >
              <option value={ALL}>All files</option>
              {report?.available_filters.excel_files.map((item) => (
                <option key={item} value={item}>
                  {item}
                </option>
              ))}
            </select>
          </label>

          <label className="form-field">
            <span>Sheet</span>
            <select
              aria-label="Sheet"
              onChange={(event) => setSheetName(event.currentTarget.value)}
              value={sheetName}
            >
              <option value={ALL}>All sheets</option>
              {report?.available_filters.sheet_names.map((item) => (
                <option key={item} value={item}>
                  {item}
                </option>
              ))}
            </select>
          </label>

          <label className="form-field">
            <span>card_key</span>
            <input
              aria-label="card_key"
              onChange={(event) => setCardKeySearch(event.currentTarget.value)}
              placeholder="Search card_key"
              value={cardKeySearch}
            />
          </label>
        </div>
      </section>

      <div className="workspace-grid validation-results-grid">
        <section className="panel panel-large">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Issues</p>
              <h3>Blocking Errors, Warnings, Info</h3>
            </div>
            <span className="status-chip status-chip-warning">
              {filteredIssues.length} shown
            </span>
          </div>
          {filteredIssues.length ? (
            <ValidationIssuesTable issues={filteredIssues} />
          ) : (
            <div className="empty-state">No validation issues match these filters</div>
          )}
        </section>

        <aside className="panel" aria-label="Duplicate card_key groups">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Duplicates</p>
              <h3>Duplicate card_key</h3>
            </div>
            <span className="status-chip status-chip-error">
              {visibleDuplicateGroups.length}
            </span>
          </div>
          {visibleDuplicateGroups.length ? (
            <DuplicateCardKeyList groups={visibleDuplicateGroups} />
          ) : (
            <div className="empty-state">No duplicate card_key issues</div>
          )}
        </aside>
      </div>
    </section>
  )
}

function resolveBuildSource(
  source: BuildSource,
  importPlanBuildAvailable: boolean,
  buildRequestAvailable: boolean
): BuildSource {
  if (source === 'import-plan' && !importPlanBuildAvailable && buildRequestAvailable) {
    return 'report-request'
  }
  if (source === 'report-request' && !buildRequestAvailable && importPlanBuildAvailable) {
    return 'import-plan'
  }
  return source
}

function ValidationSummaryCard({
  label,
  tone,
  value
}: {
  label: string
  tone: 'error' | 'warning' | 'success' | 'neutral'
  value: number | string
}) {
  return (
    <article className="metric-card validation-summary-card" data-tone={tone}>
      <span>{label}</span>
      <strong>{value}</strong>
    </article>
  )
}

function ValidationIssuesTable({ issues }: { issues: ValidationIssue[] }) {
  return (
    <div className="table-wrap">
      <table>
        <caption className="sr-only">Validation issue report</caption>
        <thead>
          <tr>
            <th scope="col">Severity</th>
            <th scope="col">Issue type</th>
            <th scope="col">Source</th>
            <th scope="col">card_key</th>
            <th scope="col">Field</th>
            <th scope="col">Suggested fix</th>
          </tr>
        </thead>
        <tbody>
          {issues.map((issue) => (
            <tr key={issue.issue_id}>
              <td>
                <span className={`status-chip status-chip-${issue.severity}`}>
                  {issue.severity}
                </span>
              </td>
              <td>
                <strong>{issue.issue_type}</strong>
                <span className="issue-message">{issue.message}</span>
              </td>
              <td>{sourceLabel(issue)}</td>
              <td>{issue.card_key ?? '-'}</td>
              <td>{issue.field_name ?? '-'}</td>
              <td>{issue.suggested_fix ?? '-'}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}

function DuplicateCardKeyList({ groups }: { groups: DuplicateCardKeyGroup[] }) {
  return (
    <div className="duplicate-issue-list">
      {groups.map((group) => (
        <article
          className="duplicate-issue validation-duplicate-issue"
          key={`${group.issue_type}-${group.group_id ?? 'global'}-${group.card_key}`}
        >
          <div>
            <span className="issue-type">
              {group.issue_type === 'duplicate_card_key_in_group'
                ? group.group_name ?? 'Group duplicate'
                : 'Global duplicate'}
            </span>
            <strong>{group.card_key}</strong>
          </div>
          <ul>
            {group.locations.map((location) => (
              <li key={`${location.excel_file}-${location.sheet_name}-${location.row_number}`}>
                {location.excel_file} / {location.sheet_name} / Row {location.row_number}
              </li>
            ))}
          </ul>
        </article>
      ))}
    </div>
  )
}

function filterDuplicateGroups(
  groups: DuplicateCardKeyGroup[],
  visibleIssues: ValidationIssue[]
): DuplicateCardKeyGroup[] {
  return groups
    .map((group) => ({
      ...group,
      locations: group.locations.filter((location) =>
        visibleIssues.some(
          (issue) =>
            issue.issue_type === group.issue_type &&
            issue.card_key === group.card_key &&
            issue.excel_file === location.excel_file &&
            issue.sheet_name === location.sheet_name &&
            issue.row_number === location.row_number
        )
      )
    }))
    .filter((group) => group.locations.length > 0)
}

function buildCsvDataUri(issues: ValidationIssue[]): string {
  const header = [
    'severity',
    'issue_type',
    'message',
    'excel_file',
    'sheet_name',
    'row_number',
    'card_key',
    'field_name',
    'suggested_fix'
  ]
  const rows = issues.map((issue) =>
    [
      issue.severity,
      issue.issue_type,
      issue.message,
      issue.excel_file,
      issue.sheet_name,
      issue.row_number,
      issue.card_key,
      issue.field_name,
      issue.suggested_fix
    ].map(csvCell).join(',')
  )
  return `data:text/csv;charset=utf-8,${encodeURIComponent([header.join(','), ...rows].join('\n'))}`
}

function sourceLabel(issue: ValidationIssue): string {
  const row = issue.row_number ? `Row ${issue.row_number}` : 'Row -'
  return `${issue.excel_file ?? '-'} / ${issue.sheet_name ?? '-'} / ${row}`
}

function csvCell(value: unknown): string {
  if (value === null || value === undefined) {
    return ''
  }
  const text = String(value)
  if (!/[",\n]/.test(text)) {
    return text
  }
  return `"${text.replace(/"/g, '""')}"`
}
