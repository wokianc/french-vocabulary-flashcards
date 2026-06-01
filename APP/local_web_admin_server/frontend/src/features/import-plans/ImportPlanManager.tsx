import { type ChangeEvent, useCallback, useEffect, useMemo, useState } from 'react'

import {
  createImportPlan,
  deleteImportPlan,
  duplicateImportPlan,
  exportImportPlanFile,
  getImportPlan,
  importPlanJson,
  listImportPlans,
  updateImportPlan,
  type ImportPlanExportFormat,
  type ImportPlanPayload,
  type SavedImportPlan,
  type SavedImportPlanSummary
} from './importPlanApi'

type RequestState = 'idle' | 'loading' | 'success' | 'error'

const MAX_PLAN_NAME_LENGTH = 120

const SAMPLE_PAYLOAD: ImportPlanPayload = {
  source_excel_files: [
    {
      file_id: 'excel-1',
      file_name: 'Nouns_A.xlsx',
      sheet_count: 1
    }
  ],
  source_sheets: [
    {
      sheet_id: 'sheet-food',
      excel_file_name: 'Nouns_A.xlsx',
      sheet_name: 'Food',
      row_count: 12,
      validation_status: 'valid'
    }
  ],
  mobile_groups: [
    {
      group_id: 'group-food',
      group_name: 'Daily Food',
      sort_order: 1,
      sheets: [
        {
          sheet_id: 'sheet-food',
          excel_file_name: 'Nouns_A.xlsx',
          sheet_name: 'Food',
          sheet_order: 1,
          row_count: 12
        }
      ]
    }
  ],
  validation_summary: {
    error_count: 0,
    warning_count: 0,
    info_count: 0
  }
}

export function ImportPlanManager() {
  const [plans, setPlans] = useState<SavedImportPlanSummary[]>([])
  const [selectedPlan, setSelectedPlan] = useState<SavedImportPlan | null>(null)
  const [planName, setPlanName] = useState('Starter Import Plan')
  const [payloadText, setPayloadText] = useState(() => formatPayload(SAMPLE_PAYLOAD))
  const [requestState, setRequestState] = useState<RequestState>('idle')
  const [notice, setNotice] = useState('Import plan storage ready')
  const [error, setError] = useState('')
  const [jsonImportName, setJsonImportName] = useState('')

  const payloadParse = useMemo(() => parsePayload(payloadText), [payloadText])
  const selectedPlanId = selectedPlan?.plan_id ?? null

  const refreshPlans = useCallback(async () => {
    setRequestState('loading')
    setError('')
    try {
      const result = await listImportPlans()
      setPlans(result)
      setNotice(result.length ? 'Saved plans loaded' : 'No saved import plans yet')
      setRequestState('success')
    } catch (fetchError) {
      setError(errorMessage(fetchError, 'Import plans could not be loaded.'))
      setRequestState('error')
    }
  }, [])

  useEffect(() => {
    void refreshPlans()
  }, [refreshPlans])

  const saveNewPlan = async () => {
    if (!payloadParse.ok) {
      setError(payloadParse.error)
      return
    }
    await runPlanAction(async () => {
      const created = await createImportPlan(planName, payloadParse.payload)
      setSelectedPlan(created)
      setPlans((currentPlans) => upsertPlanSummary(currentPlans, summaryFromPlan(created)))
      setNotice('Import plan saved')
    }, 'Import plan could not be saved.')
  }

  const updateSelectedPlan = async () => {
    if (!selectedPlanId) {
      setError('Load a saved plan before updating it.')
      return
    }
    if (!payloadParse.ok) {
      setError(payloadParse.error)
      return
    }
    await runPlanAction(async () => {
      const updated = await updateImportPlan(selectedPlanId, planName, payloadParse.payload)
      setSelectedPlan(updated)
      setPlans((currentPlans) => upsertPlanSummary(currentPlans, summaryFromPlan(updated)))
      setNotice('Import plan updated')
    }, 'Import plan could not be updated.')
  }

  const loadPlan = async (planId: string) => {
    await runPlanAction(async () => {
      const plan = await getImportPlan(planId)
      setSelectedPlan(plan)
      setPlanName(plan.plan_name)
      setPayloadText(formatPayload(plan.payload))
      setNotice(`${plan.plan_name} loaded`)
    }, 'Import plan could not be loaded.')
  }

  const duplicatePlan = async (plan: SavedImportPlanSummary) => {
    await runPlanAction(async () => {
      const duplicate = await duplicateImportPlan(plan.plan_id, copyPlanName(plan.plan_name))
      setSelectedPlan(duplicate)
      setPlanName(duplicate.plan_name)
      setPayloadText(formatPayload(duplicate.payload))
      setPlans((currentPlans) => upsertPlanSummary(currentPlans, summaryFromPlan(duplicate)))
      setNotice('Import plan duplicated')
    }, 'Import plan could not be duplicated.')
  }

  const exportPlan = async (
    plan: SavedImportPlanSummary,
    format: ImportPlanExportFormat
  ) => {
    await runPlanAction(async () => {
      const file = await exportImportPlanFile(plan.plan_id, format, plan.plan_name)
      triggerBrowserDownload(file)
      setNotice(`${format.toUpperCase()} export downloaded`)
    }, 'Import plan could not be exported.')
  }

  const deletePlan = async (plan: SavedImportPlanSummary) => {
    if (!window.confirm(`Delete ${plan.plan_name}?`)) {
      return
    }
    await runPlanAction(async () => {
      await deleteImportPlan(plan.plan_id)
      setPlans((currentPlans) =>
        currentPlans.filter((currentPlan) => currentPlan.plan_id !== plan.plan_id)
      )
      if (selectedPlanId === plan.plan_id) {
        clearEditor()
      }
      setNotice('Import plan deleted')
    }, 'Import plan could not be deleted.')
  }

  const importJsonFile = async (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.currentTarget.files?.[0]
    event.currentTarget.value = ''
    if (!file) {
      return
    }

    await runPlanAction(async () => {
      const parsed = JSON.parse(await readTextFile(file)) as Record<string, unknown>
      const imported = await importPlanJson(parsed, jsonImportName.trim() || undefined)
      setSelectedPlan(imported)
      setPlanName(imported.plan_name)
      setPayloadText(formatPayload(imported.payload))
      setPlans((currentPlans) => upsertPlanSummary(currentPlans, summaryFromPlan(imported)))
      setNotice('Import plan JSON imported')
      setJsonImportName('')
    }, 'Import plan JSON could not be imported.')
  }

  const clearEditor = () => {
    setSelectedPlan(null)
    setPlanName('Starter Import Plan')
    setPayloadText(formatPayload(SAMPLE_PAYLOAD))
    setError('')
    setNotice('Editor reset')
  }

  const runPlanAction = async (action: () => Promise<void>, fallbackMessage: string) => {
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

  return (
    <section className="import-plan-manager" aria-label="Import plan save and export">
      <div className="workspace-grid import-plan-manager-grid">
        <section className="panel panel-large">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Saved plans</p>
              <h3>Import Plan Library</h3>
            </div>
            <button
              className="secondary-action"
              disabled={requestState === 'loading'}
              onClick={() => {
                void refreshPlans()
              }}
              type="button"
            >
              Refresh Plans
            </button>
          </div>

          <StatusStrip error={error} requestState={requestState} text={notice} />

          {plans.length ? (
            <ImportPlansTable
              onDelete={(plan) => {
                void deletePlan(plan)
              }}
              onDuplicate={(plan) => {
                void duplicatePlan(plan)
              }}
              onExport={(plan, format) => {
                void exportPlan(plan, format)
              }}
              onLoad={(planId) => {
                void loadPlan(planId)
              }}
              plans={plans}
              selectedPlanId={selectedPlanId}
            />
          ) : (
            <div className="empty-state">No saved import plans</div>
          )}
        </section>

        <aside className="panel" aria-label="Import plan JSON import">
          <div className="panel-header">
            <div>
              <p className="eyebrow">Import</p>
              <h3>Import Plan JSON</h3>
            </div>
          </div>
          <label className="form-field">
            <span>Imported plan name</span>
            <input
              onChange={(event) => setJsonImportName(event.currentTarget.value)}
              placeholder="Optional override"
              value={jsonImportName}
            />
          </label>
          <label className="upload-field compact-upload">
            <span>Choose JSON file</span>
            <input
              accept="application/json,.json"
              aria-label="Import plan JSON file"
              disabled={requestState === 'loading'}
              onChange={(event) => {
                void importJsonFile(event)
              }}
              type="file"
            />
            <small>Creates a new saved plan</small>
          </label>
        </aside>
      </div>

      <section className="panel import-plan-editor" aria-label="Import plan editor">
        <div className="panel-header">
          <div>
            <p className="eyebrow">Editor</p>
            <h3>{selectedPlan ? `Editing ${selectedPlan.plan_name}` : 'New Import Plan'}</h3>
          </div>
          <span
            className={
              payloadParse.ok ? 'status-chip status-chip-success' : 'status-chip status-chip-error'
            }
          >
            {payloadParse.ok ? 'JSON valid' : 'JSON invalid'}
          </span>
        </div>

        <div className="editor-grid">
          <label className="form-field">
            <span>Plan name</span>
            <input
              aria-label="Plan name"
              maxLength={120}
              onChange={(event) => setPlanName(event.currentTarget.value)}
              value={planName}
            />
          </label>
          <div className="editor-actions" aria-label="Import plan editor actions">
            <button
              className="primary-action"
              disabled={requestState === 'loading' || !payloadParse.ok || !planName.trim()}
              onClick={() => {
                void saveNewPlan()
              }}
              type="button"
            >
              Save New Plan
            </button>
            <button
              className="secondary-action"
              disabled={
                requestState === 'loading' ||
                !payloadParse.ok ||
                !selectedPlanId ||
                !planName.trim()
              }
              onClick={() => {
                void updateSelectedPlan()
              }}
              type="button"
            >
              Update Selected
            </button>
            <button className="secondary-action" onClick={clearEditor} type="button">
              Reset Editor
            </button>
          </div>
        </div>

        <label className="json-editor-field">
          <span>Import plan payload JSON</span>
          <textarea
            aria-label="Import plan payload JSON"
            onChange={(event) => setPayloadText(event.currentTarget.value)}
            spellCheck={false}
            value={payloadText}
          />
        </label>
        {!payloadParse.ok ? (
          <div className="status-message status-message-error" role="alert">
            {payloadParse.error}
          </div>
        ) : null}
      </section>
    </section>
  )
}

function ImportPlansTable({
  onDelete,
  onDuplicate,
  onExport,
  onLoad,
  plans,
  selectedPlanId
}: {
  onDelete: (plan: SavedImportPlanSummary) => void
  onDuplicate: (plan: SavedImportPlanSummary) => void
  onExport: (plan: SavedImportPlanSummary, format: ImportPlanExportFormat) => void
  onLoad: (planId: string) => void
  plans: SavedImportPlanSummary[]
  selectedPlanId: string | null
}) {
  return (
    <div className="table-wrap">
      <table>
        <caption className="sr-only">Saved import plans</caption>
        <thead>
          <tr>
            <th scope="col">Plan</th>
            <th scope="col">Groups</th>
            <th scope="col">Source sheets</th>
            <th scope="col">Updated</th>
            <th scope="col">Actions</th>
          </tr>
        </thead>
        <tbody>
          {plans.map((plan) => (
            <tr key={plan.plan_id}>
              <th scope="row">
                <span className="plan-name-cell">{plan.plan_name}</span>
                {selectedPlanId === plan.plan_id ? (
                  <span className="status-chip status-chip-success">Loaded</span>
                ) : null}
              </th>
              <td>{plan.group_count}</td>
              <td>{plan.source_sheet_count}</td>
              <td>{formatDateTime(plan.updated_at)}</td>
              <td>
                <div className="row-actions">
                  <button
                    className="mini-action"
                    onClick={() => onLoad(plan.plan_id)}
                    type="button"
                  >
                    Load
                  </button>
                  <button
                    className="mini-action"
                    onClick={() => onDuplicate(plan)}
                    type="button"
                  >
                    Duplicate
                  </button>
                  <button
                    className="mini-action"
                    onClick={() => onExport(plan, 'json')}
                    type="button"
                  >
                    Export JSON
                  </button>
                  <button
                    className="mini-action"
                    onClick={() => onExport(plan, 'xlsx')}
                    type="button"
                  >
                    Export Excel
                  </button>
                  <button
                    className="mini-action danger-action"
                    onClick={() => onDelete(plan)}
                    type="button"
                  >
                    Delete
                  </button>
                </div>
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

function parsePayload(
  value: string
): { ok: true; payload: ImportPlanPayload } | { ok: false; error: string } {
  try {
    const parsed = JSON.parse(value) as ImportPlanPayload
    if (!Array.isArray(parsed.source_excel_files)) {
      return { ok: false, error: 'source_excel_files must be a JSON array.' }
    }
    if (!Array.isArray(parsed.source_sheets)) {
      return { ok: false, error: 'source_sheets must be a JSON array.' }
    }
    if (!Array.isArray(parsed.mobile_groups) || parsed.mobile_groups.length === 0) {
      return { ok: false, error: 'mobile_groups must contain at least one group.' }
    }
    return { ok: true, payload: parsed }
  } catch {
    return { ok: false, error: 'Payload JSON is not valid.' }
  }
}

function formatPayload(payload: ImportPlanPayload): string {
  return JSON.stringify(payload, null, 2)
}

function copyPlanName(planName: string): string {
  const suffix = ' Copy'
  const base = planName.trim() || 'Import Plan'
  return `${base.slice(0, MAX_PLAN_NAME_LENGTH - suffix.length).trimEnd()}${suffix}`
}

function summaryFromPlan(plan: SavedImportPlan): SavedImportPlanSummary {
  return {
    plan_id: plan.plan_id,
    plan_name: plan.plan_name,
    created_at: plan.created_at,
    updated_at: plan.updated_at,
    group_count: plan.group_count,
    source_sheet_count: plan.source_sheet_count
  }
}

function upsertPlanSummary(
  plans: SavedImportPlanSummary[],
  nextPlan: SavedImportPlanSummary
): SavedImportPlanSummary[] {
  const existingIndex = plans.findIndex((plan) => plan.plan_id === nextPlan.plan_id)
  if (existingIndex === -1) {
    return [nextPlan, ...plans]
  }

  return plans.map((plan, index) => (index === existingIndex ? nextPlan : plan))
}

function triggerBrowserDownload(file: { blob: Blob; filename: string }) {
  const url = URL.createObjectURL(file.blob)
  const anchor = document.createElement('a')
  anchor.href = url
  anchor.download = file.filename
  document.body.append(anchor)
  anchor.click()
  anchor.remove()
  window.setTimeout(() => URL.revokeObjectURL(url), 0)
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

function errorMessage(error: unknown, fallback: string): string {
  return error instanceof Error && error.message ? error.message : fallback
}

function readTextFile(file: File): Promise<string> {
  if (typeof file.text === 'function') {
    return file.text()
  }

  return new Promise((resolve, reject) => {
    const reader = new FileReader()
    reader.onload = () => resolve(String(reader.result ?? ''))
    reader.onerror = () => reject(reader.error ?? new Error('File could not be read.'))
    reader.readAsText(file)
  })
}
