import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { App } from '../src/app/App'
import {
  buildableValidationReport,
  callsTo,
  excelUploadResponse,
  healthResponse,
  importPlanBuildableValidationReport,
  installApiMock,
  jsonResponse,
  libraryBuildResponse,
  savedImportPlan,
  savedImportPlanSummary,
  warningOnlyValidationReport
} from './testApiMock'

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

function toSummary(plan: typeof savedImportPlan) {
  return {
    plan_id: plan.plan_id,
    plan_name: plan.plan_name,
    created_at: plan.created_at,
    updated_at: plan.updated_at,
    group_count: plan.group_count,
    source_sheet_count: plan.source_sheet_count
  }
}

function replacePlan(plans: Array<typeof savedImportPlanSummary>, nextPlan: typeof savedImportPlanSummary) {
  const index = plans.findIndex((plan) => plan.plan_id === nextPlan.plan_id)
  if (index >= 0) {
    plans[index] = nextPlan
    return
  }
  plans.push(nextPlan)
}

function stubBrowserDownload() {
  const createObjectURL = vi.fn<(blob: Blob) => string>(() => 'blob:import-plan-export')
  const revokeObjectURL = vi.fn<(url: string) => void>(() => undefined)
  Object.defineProperty(URL, 'createObjectURL', {
    configurable: true,
    value: createObjectURL
  })
  Object.defineProperty(URL, 'revokeObjectURL', {
    configurable: true,
    value: revokeObjectURL
  })
  const anchorClick = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {})
  return { anchorClick, createObjectURL, revokeObjectURL }
}

test('handles Excel and resource upload success and failure states', async () => {
  installApiMock()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Import Library' }))
  fireEvent.change(screen.getByLabelText('Excel workbooks'), {
    target: {
      files: [
        new File(['workbook'], 'nouns.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        })
      ]
    }
  })

  expect(await screen.findByText('Excel files parsed')).toBeInTheDocument()
  expect(screen.getByLabelText('Source sheet Animals from nouns.xlsx')).toBeInTheDocument()
  expect(screen.getByText('Sheet to Mobile Group Builder')).toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Resource ZIP'), {
    target: {
      files: [new File(['zip'], 'media.zip', { type: 'application/zip' })]
    }
  })

  expect(await screen.findByText('Resources scanned')).toBeInTheDocument()
  expect(screen.getAllByText('warning').length).toBeGreaterThan(0)
  expect(screen.getByText('chat.mp3')).toBeInTheDocument()

  vi.unstubAllGlobals()
  installApiMock({
    'POST /api/import/excel-files': jsonResponse({ detail: 'Workbook could not be parsed' }, 400)
  })
  render(<App />)

  const importLibraryButtons = screen.getAllByRole('button', { name: 'Import Library' })
  fireEvent.click(importLibraryButtons[importLibraryButtons.length - 1])
  const excelInputs = screen.getAllByLabelText('Excel workbooks')
  fireEvent.change(excelInputs[excelInputs.length - 1], {
    target: {
      files: [
        new File(['broken'], 'broken.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        })
      ]
    }
  })

  expect(await screen.findByRole('alert')).toHaveTextContent('Workbook could not be parsed')
})

test('recovers from a corrupt workbook upload and accepts a valid retry without remounting', async () => {
  let uploadAttempts = 0
  const fetchMock = installApiMock({
    'POST /api/import/excel-files': () => {
      uploadAttempts += 1
      if (uploadAttempts === 1) {
        return jsonResponse({ detail: 'Workbook could not be parsed' }, 400)
      }
      return excelUploadResponse
    }
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Import Library' }))
  expect(await screen.findByRole('heading', { name: 'Sheet to Mobile Group Builder' })).toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Excel workbooks'), {
    target: {
      files: [
        new File(['broken'], 'broken.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        })
      ]
    }
  })

  expect(await screen.findByRole('alert')).toHaveTextContent('Workbook could not be parsed')
  expect(screen.getByRole('button', { name: 'Import Library' })).toHaveAttribute(
    'aria-current',
    'page'
  )

  fireEvent.change(screen.getByLabelText('Excel workbooks'), {
    target: {
      files: [
        new File(['workbook'], 'nouns.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        })
      ]
    }
  })

  expect(await screen.findByText('Excel files parsed')).toBeInTheDocument()
  expect(screen.queryByRole('alert')).not.toBeInTheDocument()
  expect(screen.getByLabelText('Source sheet Animals from nouns.xlsx')).toBeInTheDocument()
  expect(callsTo(fetchMock, '/api/import/excel-files')).toHaveLength(2)
})

test('blocks build readiness when duplicate card keys are mapped into one group', async () => {
  installApiMock({
    'POST /api/import/excel-files': {
      upload_batch_id: 'excel_duplicates',
      total_files: 2,
      total_sheets: 2,
      total_rows: 2,
      media_references: [],
      files: [
        {
          file_name: 'nouns-a.xlsx',
          stored_path: 'uploads/excel/excel_duplicates/nouns-a.xlsx',
          error: null,
          sheets: [
            {
              sheet_name: 'Animals',
              row_count: 1,
              media_reference_count: 0,
              card_key_references: [{ card_key: 'chat_fr', source_row_number: 2 }]
            }
          ]
        },
        {
          file_name: 'nouns-b.xlsx',
          stored_path: 'uploads/excel/excel_duplicates/nouns-b.xlsx',
          error: null,
          sheets: [
            {
              sheet_name: 'Pets',
              row_count: 1,
              media_reference_count: 0,
              card_key_references: [{ card_key: 'chat_fr', source_row_number: 8 }]
            }
          ]
        }
      ]
    }
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Import Library' }))
  fireEvent.change(screen.getByLabelText('Excel workbooks'), {
    target: {
      files: [
        new File(['workbook-a'], 'nouns-a.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        }),
        new File(['workbook-b'], 'nouns-b.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        })
      ]
    }
  })

  const animalsRow = await screen.findByLabelText('Source sheet Animals from nouns-a.xlsx')
  const petsRow = await screen.findByLabelText('Source sheet Pets from nouns-b.xlsx')
  fireEvent.click(within(animalsRow).getByRole('button', { name: 'Add to Group 1' }))
  fireEvent.click(within(petsRow).getByRole('button', { name: 'Add to Animals' }))

  expect(screen.getByText('Build blocked')).toBeInTheDocument()
  expect(screen.getByLabelText('duplicate_card_key_in_group chat_fr')).toBeInTheDocument()
  expect(screen.getByText('nouns-a.xlsx / Animals / Row 2')).toBeInTheDocument()
  expect(screen.getByText('nouns-b.xlsx / Pets / Row 8')).toBeInTheDocument()
})

test('blocks import files that exceed runtime count and size limits before uploading', async () => {
  const fetchMock = installApiMock({
    'GET /api/health': {
      ...healthResponse,
      runtime_limits: {
        ...healthResponse.runtime_limits,
        max_upload_file_count: 1,
        max_upload_file_bytes: 4
      }
    }
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Import Library' }))
  expect(await screen.findByText(/Upload limit: 1 files, 4 B per file/)).toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Excel workbooks'), {
    target: {
      files: [
        new File(['a'], 'one.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        }),
        new File(['b'], 'two.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        })
      ]
    }
  })

  expect(await screen.findByRole('alert')).toHaveTextContent('Select 1 files or fewer.')
  expect(callsTo(fetchMock, '/api/import/excel-files')).toHaveLength(0)

  fireEvent.change(screen.getByLabelText('Excel workbooks'), {
    target: {
      files: [
        new File([new Uint8Array(8)], 'oversized.xlsx', {
          type: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
        })
      ]
    }
  })

  expect(await screen.findByText(/4 B per file/)).toBeInTheDocument()
  expect(screen.getByRole('alert')).toHaveTextContent('maximum upload file size is 4 B')
  expect(callsTo(fetchMock, '/api/import/excel-files')).toHaveLength(0)

  fireEvent.change(screen.getByLabelText('Resource ZIP'), {
    target: {
      files: [
        new File([new Uint8Array(8)], 'oversized-media.zip', { type: 'application/zip' })
      ]
    }
  })

  expect(
    (await screen.findAllByRole('alert')).some((alert) =>
      alert.textContent?.includes('oversized-media.zip is 8 B; maximum upload file size is 4 B.')
    )
  ).toBe(true)
  expect(callsTo(fetchMock, '/api/import/resources')).toHaveLength(0)
  expect(
    callsTo(fetchMock, '/api/import/excel-files').length +
      callsTo(fetchMock, '/api/import/resources').length
  ).toBe(0)
})

test('covers import plan load, copy, delete, and non-empty JSON and Excel export downloads', async () => {
  const jsonExportUrl = `/api/import-plans/${savedImportPlanSummary.plan_id}/export.json`
  const excelExportUrl = `/api/import-plans/${savedImportPlanSummary.plan_id}/export.xlsx`
  const fetchMock = installApiMock({
    [`GET ${jsonExportUrl}`]: new Response(JSON.stringify(savedImportPlan), {
      headers: {
        'Content-Disposition': 'attachment; filename="daily-food-plan.json"',
        'Content-Type': 'application/json'
      }
    }),
    [`GET ${excelExportUrl}`]: new Response(new Uint8Array([80, 75, 3, 4]), {
      headers: {
        'Content-Disposition': 'attachment; filename="daily-food-plan.xlsx"',
        'Content-Type':
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'
      }
    })
  })
  const { anchorClick, createObjectURL } = stubBrowserDownload()
  vi.spyOn(window, 'confirm').mockReturnValue(true)
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))

  expect(await screen.findByRole('heading', { name: 'Import Plan Library' })).toBeInTheDocument()
  fireEvent.click(screen.getByRole('button', { name: 'Export JSON' }))
  await waitFor(() => expect(callsTo(fetchMock, jsonExportUrl)).toHaveLength(1))
  expect(createObjectURL).toHaveBeenCalledWith(expect.objectContaining({ size: expect.any(Number) }))
  expect((createObjectURL.mock.calls[0][0] as Blob).size).toBeGreaterThan(0)
  expect(anchorClick).toHaveBeenCalledTimes(1)
  expect(await screen.findByText('JSON export downloaded')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Export Excel' }))
  await waitFor(() => expect(callsTo(fetchMock, excelExportUrl)).toHaveLength(1))
  expect((createObjectURL.mock.calls[1][0] as Blob).size).toBeGreaterThan(0)
  expect(anchorClick).toHaveBeenCalledTimes(2)
  expect(await screen.findByText('XLSX export downloaded')).toBeInTheDocument()
  expect(callsTo(fetchMock, '/api/admin/session')).toHaveLength(0)
  expect(
    fetchMock.mock.calls.filter(([input]) => String(input).includes('/export.'))
  ).toHaveLength(2)

  expect(screen.getByRole('button', { name: 'Export JSON' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Export Excel' })).toBeInTheDocument()

  await waitFor(() =>
    expect(URL.revokeObjectURL).toHaveBeenCalledWith('blob:import-plan-export')
  )

  fireEvent.click(screen.getByRole('button', { name: 'Load' }))
  expect(await screen.findByText('Daily Food Plan loaded')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Duplicate' }))
  expect(await screen.findByText('Import plan duplicated')).toBeInTheDocument()

  const originalPlanRow = screen.getByText('Daily Food Plan').closest('tr') as HTMLElement
  fireEvent.click(within(originalPlanRow).getByRole('button', { name: 'Delete' }))
  expect(await screen.findByText('Import plan deleted')).toBeInTheDocument()
  expect(fetchMock).toHaveBeenCalledWith(
    `/api/import-plans/${savedImportPlanSummary.plan_id}`,
    expect.objectContaining({ method: 'DELETE' })
  )
})

test('persists import plan actions without redundant list refetches and reloads after remount', async () => {
  const plans = [savedImportPlanSummary]
  const fullPlans = new Map([[savedImportPlan.plan_id, savedImportPlan]])
  let listRequests = 0
  const fetchMock = installApiMock({
    'GET /api/import-plans': () => {
      listRequests += 1
      return { plans: [...plans] }
    },
    [`GET /api/import-plans/${savedImportPlanSummary.plan_id}`]: () =>
      fullPlans.get(savedImportPlanSummary.plan_id) ?? savedImportPlan,
    'POST /api/import-plans': (_input: RequestInfo | URL, init: RequestInit | undefined) => {
      const body = JSON.parse(String(init?.body)) as {
        payload: typeof savedImportPlan.payload
        plan_name: string
      }
      const created = {
        ...savedImportPlan,
        plan_id: 'plan-created',
        plan_name: body.plan_name,
        payload: body.payload
      }
      fullPlans.set(created.plan_id, created)
      plans.push(toSummary(created))
      return created
    },
    'GET /api/import-plans/plan-created': () => fullPlans.get('plan-created') ?? savedImportPlan,
    'PUT /api/import-plans/plan-created': (
      _input: RequestInfo | URL,
      init: RequestInit | undefined
    ) => {
      const body = JSON.parse(String(init?.body)) as {
        payload: typeof savedImportPlan.payload
        plan_name: string
      }
      const updated = {
        ...(fullPlans.get('plan-created') ?? savedImportPlan),
        plan_id: 'plan-created',
        plan_name: body.plan_name,
        payload: body.payload
      }
      fullPlans.set(updated.plan_id, updated)
      replacePlan(plans, toSummary(updated))
      return updated
    },
    'POST /api/import-plans/plan-created/duplicate': (
      _input: RequestInfo | URL,
      init: RequestInit | undefined
    ) => {
      const body = JSON.parse(String(init?.body)) as { plan_name?: string }
      const duplicate = {
        ...(fullPlans.get('plan-created') ?? savedImportPlan),
        plan_id: 'plan-copy',
        plan_name: body.plan_name ?? 'Focused Daily Plan Copy'
      }
      fullPlans.set(duplicate.plan_id, duplicate)
      plans.push(toSummary(duplicate))
      return duplicate
    },
    'DELETE /api/import-plans/plan-copy': () => {
      const index = plans.findIndex((plan) => plan.plan_id === 'plan-copy')
      if (index >= 0) {
        plans.splice(index, 1)
      }
      fullPlans.delete('plan-copy')
      return new Response(null, { status: 204 })
    }
  })
  const confirmSpy = vi.spyOn(window, 'confirm')
  confirmSpy.mockReturnValueOnce(false).mockReturnValueOnce(true)
  const { unmount } = render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))
  expect(await screen.findByRole('heading', { name: 'Import Plan Library' })).toBeInTheDocument()
  expect(listRequests).toBe(1)

  fireEvent.change(screen.getByLabelText('Plan name'), {
    target: { value: 'Focused Daily Plan' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Save New Plan' }))

  expect(await screen.findByText('Import plan saved')).toBeInTheDocument()
  expect(screen.getByText('Focused Daily Plan')).toBeInTheDocument()
  expect(listRequests).toBe(1)

  unmount()
  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))
  expect(await screen.findByText('Focused Daily Plan')).toBeInTheDocument()
  expect(listRequests).toBe(2)

  fireEvent.click(within(screen.getByText('Focused Daily Plan').closest('tr') as HTMLElement).getByRole('button', { name: 'Load' }))
  expect(await screen.findByText('Focused Daily Plan loaded')).toBeInTheDocument()
  fireEvent.change(screen.getByLabelText('Plan name'), {
    target: { value: 'Focused Daily Plan Updated' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Update Selected' }))

  expect(await screen.findByText('Import plan updated')).toBeInTheDocument()
  expect(screen.getByText('Focused Daily Plan Updated')).toBeInTheDocument()
  expect(listRequests).toBe(2)

  fireEvent.click(within(screen.getByText('Focused Daily Plan Updated').closest('tr') as HTMLElement).getByRole('button', { name: 'Duplicate' }))
  expect(await screen.findByText('Import plan duplicated')).toBeInTheDocument()
  expect(screen.getByText('Focused Daily Plan Updated Copy')).toBeInTheDocument()
  expect(listRequests).toBe(2)

  const copyRow = screen.getByText('Focused Daily Plan Updated Copy').closest('tr') as HTMLElement
  fireEvent.click(within(copyRow).getByRole('button', { name: 'Delete' }))
  expect(screen.getByText('Focused Daily Plan Updated Copy')).toBeInTheDocument()
  expect(callsTo(fetchMock, '/api/import-plans/plan-copy')).toHaveLength(0)

  fireEvent.click(within(copyRow).getByRole('button', { name: 'Delete' }))
  expect(await screen.findByText('Import plan deleted')).toBeInTheDocument()
  expect(screen.queryByText('Focused Daily Plan Updated Copy')).not.toBeInTheDocument()
  expect(callsTo(fetchMock, '/api/import-plans/plan-copy')).toHaveLength(1)
  expect(listRequests).toBe(2)
})

test('filters validation issues and blocks build when duplicate card_key errors exist', async () => {
  installApiMock()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
  expect(screen.getAllByText('duplicate_card_key_global')).toHaveLength(2)
  expect(screen.getByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.getByRole('link', { name: 'Export Report' })).toHaveAttribute(
    'download',
    'validation-report.csv'
  )
  expect(screen.getByRole('button', { name: 'Build Library' })).toBeDisabled()

  fireEvent.change(screen.getByLabelText('Severity'), { target: { value: 'warning' } })
  expect(screen.getByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.queryByText('duplicate_card_key_global')).not.toBeInTheDocument()

  const duplicatePanel = screen.getByLabelText('Duplicate card_key groups')
  expect(within(duplicatePanel).getByText('No duplicate card_key issues')).toBeInTheDocument()
})

test('shows build payload gap when validation allows build but no payload exists', async () => {
  const fetchMock = installApiMock({
    'GET /api/validation/report': warningOnlyValidationReport
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
  expect(screen.getByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.getByText('unreferenced_media_info')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Build Library' })).toBeDisabled()
  expect(
    screen.getByText('Build source is not available for this validation run.')
  ).toBeInTheDocument()
  expect(callsTo(fetchMock, '/api/library/build')).toHaveLength(0)
  expect(callsTo(fetchMock, '/api/library/build-from-import-plan')).toHaveLength(0)
})

test('builds library from the import plan attached to the validation report', async () => {
  const fetchMock = installApiMock({
    'GET /api/validation/report': importPlanBuildableValidationReport
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Build Library' })).toBeEnabled()

  fireEvent.click(screen.getByRole('button', { name: 'Build Library' }))

  expect(await screen.findByText(/Library built: 20260513T120000Z_feed1234/)).toBeInTheDocument()
  const buildCalls = callsTo(fetchMock, '/api/library/build-from-import-plan')
  expect(buildCalls).toHaveLength(1)
  expect(JSON.parse(String(buildCalls[0][1]?.body))).toEqual({
    import_plan_id: savedImportPlanSummary.plan_id
  })
})

test('locks Build Library while an import-plan build is in flight', async () => {
  let buildRequests = 0
  let releaseBuild: () => void = () => undefined
  const buildStarted = new Promise<void>((resolve) => {
    releaseBuild = resolve
  })
  const fetchMock = installApiMock({
    'GET /api/validation/report': importPlanBuildableValidationReport,
    'POST /api/library/build-from-import-plan': async () => {
      buildRequests += 1
      await buildStarted
      return libraryBuildResponse
    }
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
  const buildButton = screen.getByRole('button', { name: 'Build Library' })
  fireEvent.click(buildButton)
  fireEvent.click(buildButton)

  expect(await screen.findByText('Building library bundle...')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Building' })).toBeDisabled()
  expect(buildRequests).toBe(1)
  expect(callsTo(fetchMock, '/api/library/build-from-import-plan')).toHaveLength(1)

  releaseBuild()

  expect(await screen.findByText(/Library built:/)).toBeInTheDocument()
})

test('refreshes the top library version after an import-plan build', async () => {
  let healthCalls = 0
  installApiMock({
    'GET /api/health': () => {
      healthCalls += 1
      return {
        ...healthResponse,
        library_version: healthCalls === 1 ? 'not_built' : '20260513T120000Z_feed1234',
        time:
          healthCalls === 1
            ? '2026-05-13T12:00:00.000Z'
            : '2026-05-13T12:01:00.000Z'
      }
    },
    'GET /api/validation/report': importPlanBuildableValidationReport
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))
  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
  expect(within(screen.getByLabelText('Server status summary')).getByText('not_built')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Build Library' }))

  expect(await screen.findByText(/Library built: 20260513T120000Z_feed1234/)).toBeInTheDocument()
  expect(
    await within(screen.getByLabelText('Server status summary')).findByText(
      '20260513T120000Z_feed1234'
    )
  ).toBeInTheDocument()
})

test('clears stale build status when the validation report is refreshed', async () => {
  installApiMock({
    'GET /api/validation/report': importPlanBuildableValidationReport
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
  fireEvent.click(screen.getByRole('button', { name: 'Build Library' }))
  expect(await screen.findByText(/Library built: 20260513T120000Z_feed1234/)).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Refresh Report' }))

  await waitFor(() => {
    expect(screen.queryByText(/Library built: 20260513T120000Z_feed1234/)).not.toBeInTheDocument()
  })
})

test('builds library when validation contains warnings and a backend build payload', async () => {
  const fetchMock = installApiMock({
    'GET /api/validation/report': buildableValidationReport
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
  expect(screen.getByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.getByText('unreferenced_media_info')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Build Library' })).toBeEnabled()

  fireEvent.click(screen.getByRole('button', { name: 'Build Library' }))

  expect(await screen.findByText(/Library built: 20260513T140000Z_abcd1234/)).toBeInTheDocument()
  expect(screen.getByRole('link', { name: 'Download Bundle' })).toHaveAttribute(
    'href',
    '/api/library/bundle'
  )
  const buildCalls = callsTo(fetchMock, '/api/library/build')
  expect(buildCalls).toHaveLength(1)
  expect(buildCalls[0][1]).toEqual(
    expect.objectContaining({
      method: 'POST',
      headers: expect.objectContaining({
        'Content-Type': 'application/json',
        'X-Admin-CSRF': 'admin-session-test',
        'X-Admin-Session': 'admin-session-test'
      })
    })
  )
  const requestBody = JSON.parse(String(buildCalls[0][1]?.body)) as Record<string, unknown>
  expect(requestBody).toEqual(
    expect.objectContaining({
      library_id: 'default',
      library_name: 'Warning Only Library',
      validation_error_count: 0,
      validation_warning_count: 1,
      validation_info_count: 1
    })
  )
})
