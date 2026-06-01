import { fireEvent, render, screen, waitFor, within } from '@testing-library/react'
import { beforeEach, expect, test, vi } from 'vitest'

import { App } from '../src/app/App'

const runtimeLimitsResponse = {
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

const healthResponse = {
  status: 'ok',
  server_name: 'French Vocabulary Local Server',
  version: '0.1.0-w04',
  library_version: 'not_built',
  time: '2026-05-12T03:20:00.000Z',
  data_dir: 'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer',
  api_base_path: '/api',
  local_url: 'http://localhost:8765',
  lan_url: 'http://192.168.1.20:8765',
  mdns_status: 'disabled',
  runtime_limits: runtimeLimitsResponse,
  security_boundary: {
    network_scope: 'local_lan_only',
    admin_access: 'localhost_only_until_admin_login',
    mobile_api_access: 'lan_allowed_with_bearer_session',
    public_internet: 'disabled',
    cors_allowed_origins: ['http://localhost:5173', 'http://127.0.0.1:5173'],
    cors_rejected_origins: ['*'],
    security_headers: [
      'Content-Security-Policy',
      'X-Content-Type-Options',
      'X-Frame-Options'
    ],
    warnings: ['Server is listening on all interfaces for same-LAN mobile access.']
  }
}

const dashboardResponse = {
  server: {
    status: 'ok',
    server_name: 'French Vocabulary Local Server',
    version: '0.1.0-w16',
    local_url: 'http://localhost:8765',
    lan_url: 'http://192.168.1.20:8765',
    manual_connection_url: 'http://192.168.1.20:8765',
    mdns_status: 'disabled',
    mdns_enabled: false,
    bind_warning:
      'Server is listening on all interfaces for same-LAN mobile access. Do not expose this port to the public internet.',
    runtime_limits: runtimeLimitsResponse
  },
  library: {
    has_active_library: true,
    library_version: '20260512T101500Z_ab12cd34',
    last_build_time: '2026-05-12T10:15:00.000Z',
    group_count: 4,
    card_count: 120,
    media_count: 80,
    bundle_status: 'available'
  },
  users: {
    user_count: 2,
    active_device_count: 1,
    active_device_limit: 3
  },
  sync: {
    last_sync_time: '2026-05-12T10:22:00.000Z'
  },
  validation: {
    latest_status: 'failed',
    error_count: 1,
    warning_count: 2,
    info_count: 0,
    latest_run_at: '2026-05-12T10:20:00.000Z',
    recent_issues: [
      {
        severity: 'error',
        issue_type: 'missing_required_column',
        message: 'Missing required column: gender',
        excel_file: 'Animals.xlsx',
        sheet_name: 'Nouns',
        row_number: 1,
        card_key: null,
        field_name: 'gender',
        suggested_fix: 'Add the fixed gender column.'
      }
    ]
  }
}

const logsResponse = {
  server_log_path: 'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer\\logs\\server.log',
  installer_log_directory: '<PROJECT_ROOT>\\APP\\local_web_admin_server\\logs',
  entries: [
    {
      timestamp: '2026-05-12T10:24:00+0000',
      level: 'INFO',
      source: 'backend.app.main',
      message: 'GET /api/health 200 3.2ms'
    },
    {
      timestamp: '2026-05-12T10:25:00+0000',
      level: 'ERROR',
      source: 'backend.app.main',
      message: 'Validation report failed to save'
    }
  ],
  installer_logs: [
    {
      file_name: 'install_env_20260512_101010_abcd1234.log',
      path: '<PROJECT_ROOT>\\APP\\local_web_admin_server\\logs\\install_env_20260512_101010_abcd1234.log',
      size_bytes: 2048,
      modified_at: '2026-05-12T10:10:10.000Z'
    }
  ]
}

const adminSessionResponse = {
  status: 'ready',
  session_token: 'admin-session-test',
  csrf_token: 'admin-session-test',
  access: 'localhost_admin_session'
}

function adminSessionJsonResponse() {
  return {
    ok: true,
    json: async () => adminSessionResponse
  }
}

function isAdminSessionRequest(input: RequestInfo | URL, init?: RequestInit) {
  return String(input) === '/api/admin/session' && (init?.method ?? 'GET') === 'GET'
}

function createDataTransfer() {
  const store = new Map<string, string>()
  return {
    dropEffect: 'copy',
    effectAllowed: 'all',
    getData: (key: string) => store.get(key) ?? '',
    setData: (key: string, value: string) => {
      store.set(key, value)
    }
  }
}

const emptyValidationReport = {
  validation_run_id: null,
  status: 'not_started',
  summary: {
    error_count: 0,
    warning_count: 0,
    info_count: 0,
    blocking_error_count: 0,
    build_allowed: false
  },
  issues: [],
  duplicate_card_keys: [],
  available_filters: {
    severities: [],
    excel_files: [],
    sheet_names: []
  },
  filtered_issue_count: 0,
  created_at: null
}

const validationReportResponse = {
  validation_run_id: 'run_w10',
  status: 'failed',
  summary: {
    error_count: 2,
    warning_count: 1,
    info_count: 0,
    blocking_error_count: 2,
    build_allowed: false
  },
  issues: [
    {
      issue_id: 'issue-1',
      severity: 'error',
      issue_type: 'duplicate_card_key_global',
      message: 'Duplicate card_key across different source rows: chat_fr',
      excel_file: 'Animals_A.xlsx',
      sheet_name: 'Pets',
      row_number: 2,
      card_key: 'chat_fr',
      field_name: 'card_key',
      suggested_fix: 'Keep one source row for this card_key or rename the duplicate.',
      group_id: null,
      group_name: null
    },
    {
      issue_id: 'issue-2',
      severity: 'error',
      issue_type: 'duplicate_card_key_global',
      message: 'Duplicate card_key across different source rows: chat_fr',
      excel_file: 'Animals_B.xlsx',
      sheet_name: 'Common',
      row_number: 8,
      card_key: 'chat_fr',
      field_name: 'card_key',
      suggested_fix: 'Keep one source row for this card_key or rename the duplicate.',
      group_id: null,
      group_name: null
    },
    {
      issue_id: 'issue-3',
      severity: 'warning',
      issue_type: 'missing_audio_warning',
      message: 'Referenced audio file is missing: chat.mp3',
      excel_file: 'Animals_A.xlsx',
      sheet_name: 'Pets',
      row_number: 2,
      card_key: 'chat_fr',
      field_name: 'word_audio',
      suggested_fix: 'Add the exact referenced audio file.',
      group_id: null,
      group_name: null
    }
  ],
  duplicate_card_keys: [
    {
      card_key: 'chat_fr',
      issue_type: 'duplicate_card_key_global',
      severity: 'error',
      group_id: null,
      group_name: null,
      locations: [
        {
          excel_file: 'Animals_A.xlsx',
          sheet_name: 'Pets',
          row_number: 2
        },
        {
          excel_file: 'Animals_B.xlsx',
          sheet_name: 'Common',
          row_number: 8
        }
      ]
    }
  ],
  available_filters: {
    severities: ['error', 'warning'],
    excel_files: ['Animals_A.xlsx', 'Animals_B.xlsx'],
    sheet_names: ['Pets', 'Common']
  },
  filtered_issue_count: 3,
  created_at: '2026-05-12T03:22:00.000Z'
}

beforeEach(() => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/validation/report') {
        return {
          ok: true,
          json: async () => emptyValidationReport
        }
      }
      if (url === '/api/server/dashboard') {
        return {
          ok: true,
          json: async () => dashboardResponse
        }
      }
      if (url === '/api/server/logs') {
        return {
          ok: true,
          json: async () => logsResponse
        }
      }
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      return {
        ok: true,
        json: async () => healthResponse
      }
    })
  )
})

test('renders the W05 admin shell with navigation and server status', async () => {
  render(<App />)

  expect(screen.getByRole('navigation', { name: 'Admin sections' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Import Plans' })).toBeInTheDocument()
  expect(screen.getByRole('heading', { name: 'Operations Dashboard' })).toBeInTheDocument()

  const statusSummary = screen.getByLabelText('Server status summary')
  expect(within(statusSummary).getByText('Server status')).toBeInTheDocument()
  expect(within(statusSummary).getByText('LAN URL')).toBeInTheDocument()
  expect(within(statusSummary).getByText('Library version')).toBeInTheDocument()
  expect(await within(statusSummary).findByText('Ready')).toBeInTheDocument()
  expect(within(statusSummary).getByText('http://192.168.1.20:8765')).toBeInTheDocument()

  expect(await screen.findByRole('heading', { name: 'Server Health' })).toBeInTheDocument()
})

test('renders W16 server dashboard with runtime, build, sync, and validation status', async () => {
  render(<App />)

  expect(await screen.findByLabelText('Server dashboard')).toBeInTheDocument()
  expect(screen.getByText('4')).toBeInTheDocument()
  expect(screen.getByText('120')).toBeInTheDocument()
  expect(screen.getByText('80')).toBeInTheDocument()
  expect(screen.getByText('1 / 3')).toBeInTheDocument()
  expect(screen.getAllByText('http://192.168.1.20:8765').length).toBeGreaterThan(0)
  expect(screen.getAllByText('20260512T101500Z_ab12cd34').length).toBeGreaterThan(0)
  expect(screen.getByText('missing_required_column')).toBeInTheDocument()
  expect(screen.getByText('Animals.xlsx / Nouns / Row 1')).toBeInTheDocument()
})

test('renders W16 logs with runtime entries and separate installer summaries', async () => {
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Logs' }))

  expect(await screen.findByLabelText('Server logs')).toBeInTheDocument()
  expect(screen.getByText('GET /api/health 200 3.2ms')).toBeInTheDocument()
  expect(screen.getByText('Validation report failed to save')).toBeInTheDocument()
  expect(screen.getByText('install_env_20260512_101010_abcd1234.log')).toBeInTheDocument()
  expect(screen.getByText(/server\.log$/)).toBeInTheDocument()
})

test('falls back to the local URL when no LAN URL is available', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async () => ({
      ok: true,
      json: async () => ({ ...healthResponse, lan_url: null })
    }))
  )

  render(<App />)

  const statusSummary = screen.getByLabelText('Server status summary')
  expect(await within(statusSummary).findByText('http://localhost:8765')).toBeInTheDocument()
})

test('renders W20 security boundaries in settings', async () => {
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Settings' }))

  expect(await screen.findByRole('heading', { name: 'Security Rules' })).toBeInTheDocument()
  expect(screen.getByText('Local Lan Only')).toBeInTheDocument()
  expect(screen.getByText('Localhost Only Until Admin Login')).toBeInTheDocument()
  expect(screen.getByText('Lan Allowed With Bearer Session')).toBeInTheDocument()
  expect(screen.getByText('Disabled')).toBeInTheDocument()
  expect(screen.getByText('http://localhost:5173, http://127.0.0.1:5173')).toBeInTheDocument()
  expect(screen.getByText('*')).toBeInTheDocument()
})

test('shows the W17 final library Excel export when an active library exists', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async () => ({
      ok: true,
      json: async () => ({
        ...healthResponse,
        library_version: '20260512T073015Z_ab12cd34'
      })
    }))
  )

  render(<App />)

  const exportLink = await screen.findByRole('link', {
    name: 'Export Final Library Excel'
  })
  expect(exportLink).toHaveAttribute('href', '/api/library/final-library.xlsx')
  expect(exportLink).toHaveAttribute('download')
})

test('switches the page-specific workspace from the sidebar', async () => {
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(screen.getByRole('heading', { name: 'Validation Workspace' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Validation' })).toHaveAttribute(
    'aria-current',
    'page'
  )
  expect(await screen.findByText('Ready')).toBeInTheDocument()
})

const savedImportPlanSummary = {
  plan_id: '7a0f8d08-0401-4a28-9a44-2c573ec61a47',
  plan_name: 'Daily Food Plan',
  created_at: '2026-05-12T03:20:00Z',
  updated_at: '2026-05-12T03:25:00Z',
  group_count: 1,
  source_sheet_count: 1
}

const savedImportPlan = {
  ...savedImportPlanSummary,
  schema_version: 1,
  payload: {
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
}

test('renders W09 saved import plans with JSON and Excel exports', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }
      if (url === '/api/import-plans') {
        return {
          ok: true,
          json: async () => ({ plans: [savedImportPlanSummary] })
        }
      }
      if (url === `/api/import-plans/${savedImportPlanSummary.plan_id}`) {
        return {
          ok: true,
          json: async () => savedImportPlan
        }
      }
      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${url}` })
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))

  expect(await screen.findByRole('heading', { name: 'Import Plan Library' })).toBeInTheDocument()
  expect(screen.getByText('Daily Food Plan')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Export JSON' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Export Excel' })).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Load' }))
  expect(await screen.findByText('Daily Food Plan loaded')).toBeInTheDocument()
  expect(screen.getByLabelText('Plan name')).toHaveValue('Daily Food Plan')
})

test('saves a new W09 import plan from the JSON editor', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = String(input)
      const method = init?.method ?? 'GET'
      if (isAdminSessionRequest(input, init)) {
        return adminSessionJsonResponse()
      }
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }
      if (url === '/api/import-plans' && method === 'GET') {
        return {
          ok: true,
          json: async () => ({ plans: [] })
        }
      }
      if (url === '/api/import-plans' && method === 'POST') {
        return {
          ok: true,
          json: async () => savedImportPlan
        }
      }
      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${method} ${url}` })
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))

  expect(await screen.findByText('No saved import plans')).toBeInTheDocument()
  fireEvent.change(screen.getByLabelText('Plan name'), {
    target: { value: 'Daily Food Plan' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Save New Plan' }))

  expect(await screen.findByText('Import plan saved')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/import-plans',
    expect.objectContaining({
      method: 'POST',
      body: expect.stringContaining('"plan_name":"Daily Food Plan"')
    })
  )
})

test('blocks W09 save actions when import plan JSON is invalid', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }
      if (url === '/api/import-plans') {
        return {
          ok: true,
          json: async () => ({ plans: [] })
        }
      }
      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${url}` })
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))

  fireEvent.change(await screen.findByLabelText('Import plan payload JSON'), {
    target: { value: '{' }
  })

  expect(screen.getByText('JSON invalid')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Save New Plan' })).toBeDisabled()
  expect(screen.getByText('Payload JSON is not valid.')).toBeInTheDocument()
})

test('imports a W09 JSON plan file with an optional name override', async () => {
  const importedPlan = {
    ...savedImportPlan,
    plan_id: '8b0f8d08-0401-4a28-9a44-2c573ec61a48',
    plan_name: 'Imported Daily Food'
  }

  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = String(input)
      const method = init?.method ?? 'GET'
      if (isAdminSessionRequest(input, init)) {
        return adminSessionJsonResponse()
      }
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }
      if (url === '/api/import-plans' && method === 'GET') {
        return {
          ok: true,
          json: async () => ({ plans: [] })
        }
      }
      if (url === '/api/import-plans/import-json' && method === 'POST') {
        return {
          ok: true,
          json: async () => importedPlan
        }
      }
      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${method} ${url}` })
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))
  fireEvent.change(await screen.findByPlaceholderText('Optional override'), {
    target: { value: 'Imported Daily Food' }
  })
  fireEvent.change(screen.getByLabelText('Import plan JSON file'), {
    target: {
      files: [
        new File([JSON.stringify(savedImportPlan)], 'daily-food-plan.json', {
          type: 'application/json'
        })
      ]
    }
  })

  expect(await screen.findByText('Import plan JSON imported')).toBeInTheDocument()
  expect(screen.getByLabelText('Plan name')).toHaveValue('Imported Daily Food')
  expect(fetch).toHaveBeenCalledWith(
    '/api/import-plans/import-json',
    expect.objectContaining({
      method: 'POST',
      body: expect.stringContaining('"plan_name":"Imported Daily Food"')
    })
  )
})

test('updates, duplicates, and deletes a selected W09 import plan', async () => {
  const updatedPlan = {
    ...savedImportPlan,
    plan_name: 'Updated Daily Food'
  }
  const duplicatedPlan = {
    ...savedImportPlan,
    plan_id: '9c0f8d08-0401-4a28-9a44-2c573ec61a49',
    plan_name: 'Updated Daily Food Copy'
  }
  let plans = [savedImportPlanSummary]
  vi.spyOn(window, 'confirm').mockReturnValue(true)
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = String(input)
      const method = init?.method ?? 'GET'
      if (isAdminSessionRequest(input, init)) {
        return adminSessionJsonResponse()
      }
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }
      if (url === '/api/import-plans' && method === 'GET') {
        return {
          ok: true,
          json: async () => ({ plans })
        }
      }
      if (url === `/api/import-plans/${savedImportPlanSummary.plan_id}` && method === 'GET') {
        return {
          ok: true,
          json: async () => savedImportPlan
        }
      }
      if (url === `/api/import-plans/${savedImportPlanSummary.plan_id}` && method === 'PUT') {
        plans = [{ ...savedImportPlanSummary, plan_name: updatedPlan.plan_name }]
        return {
          ok: true,
          json: async () => updatedPlan
        }
      }
      if (
        url === `/api/import-plans/${savedImportPlanSummary.plan_id}/duplicate` &&
        method === 'POST'
      ) {
        plans = [duplicatedPlan, { ...savedImportPlanSummary, plan_name: updatedPlan.plan_name }]
        return {
          ok: true,
          json: async () => duplicatedPlan
        }
      }
      if (url === `/api/import-plans/${duplicatedPlan.plan_id}` && method === 'DELETE') {
        plans = [{ ...savedImportPlanSummary, plan_name: updatedPlan.plan_name }]
        return {
          ok: true
        }
      }
      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${method} ${url}` })
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))
  fireEvent.click(await screen.findByRole('button', { name: 'Load' }))
  expect(await screen.findByText('Daily Food Plan loaded')).toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Plan name'), {
    target: { value: 'Updated Daily Food' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Update Selected' }))
  expect(await screen.findByText('Import plan updated')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    `/api/import-plans/${savedImportPlanSummary.plan_id}`,
    expect.objectContaining({
      method: 'PUT',
      body: expect.stringContaining('"plan_name":"Updated Daily Food"')
    })
  )

  fireEvent.click(screen.getByRole('button', { name: 'Duplicate' }))
  expect(await screen.findByText('Import plan duplicated')).toBeInTheDocument()
  expect(screen.getByLabelText('Plan name')).toHaveValue('Updated Daily Food Copy')

  fireEvent.click(screen.getAllByRole('button', { name: 'Delete' })[0])
  expect(await screen.findByText('Import plan deleted')).toBeInTheDocument()
  expect(screen.getByLabelText('Plan name')).toHaveValue('Starter Import Plan')
})

test('duplicates a W09 import plan with a long name without exceeding the name limit', async () => {
  const longName = 'A'.repeat(120)
  const expectedCopyName = `${'A'.repeat(115)} Copy`
  const longPlanSummary = {
    ...savedImportPlanSummary,
    plan_name: longName
  }
  const duplicatedPlan = {
    ...savedImportPlan,
    plan_id: '9c0f8d08-0401-4a28-9a44-2c573ec61a50',
    plan_name: expectedCopyName
  }

  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = String(input)
      const method = init?.method ?? 'GET'
      if (isAdminSessionRequest(input, init)) {
        return adminSessionJsonResponse()
      }
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }
      if (url === '/api/import-plans' && method === 'GET') {
        return {
          ok: true,
          json: async () => ({ plans: [longPlanSummary] })
        }
      }
      if (url === `/api/import-plans/${longPlanSummary.plan_id}/duplicate` && method === 'POST') {
        return {
          ok: true,
          json: async () => duplicatedPlan
        }
      }
      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${method} ${url}` })
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))
  fireEvent.click(await screen.findByRole('button', { name: 'Duplicate' }))

  expect(await screen.findByText('Import plan duplicated')).toBeInTheDocument()
  expect(screen.getByLabelText('Plan name')).toHaveValue(expectedCopyName)
  expect(fetch).toHaveBeenCalledWith(
    `/api/import-plans/${longPlanSummary.plan_id}/duplicate`,
    expect.objectContaining({
      method: 'POST',
      body: JSON.stringify({ plan_name: expectedCopyName })
    })
  )
  expect(expectedCopyName).toHaveLength(120)
})

test('renders the W10 validation report with duplicate card locations and filters', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/validation/report') {
        return {
          ok: true,
          json: async () => validationReportResponse
        }
      }

      return {
        ok: true,
        json: async () => healthResponse
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByRole('heading', { name: 'Duplicate card_key' })).toBeInTheDocument()
  expect(screen.getAllByText('chat_fr').length).toBeGreaterThan(0)
  expect(screen.getAllByText('Animals_A.xlsx / Pets / Row 2').length).toBeGreaterThan(0)
  expect(screen.getAllByText('Animals_B.xlsx / Common / Row 8').length).toBeGreaterThan(0)
  expect(screen.getByRole('button', { name: 'Build Library' })).toBeDisabled()
  expect(screen.getByRole('link', { name: 'Export Report' })).toHaveAttribute(
    'download',
    'validation-report.csv'
  )

  fireEvent.change(screen.getByLabelText('Severity'), {
    target: { value: 'warning' }
  })

  expect(screen.getByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.getByText(/chat\.mp3/)).toBeInTheDocument()
  expect(screen.queryByText('duplicate_card_key_global')).not.toBeInTheDocument()
})

test('renders separate W10 group duplicate locations after persistence', async () => {
  const groupDuplicateReport = {
    ...emptyValidationReport,
    validation_run_id: 'run_w10_groups',
    status: 'failed',
    summary: {
      error_count: 4,
      warning_count: 0,
      info_count: 0,
      blocking_error_count: 4,
      build_allowed: false
    },
    issues: [
      {
        issue_id: 'group-issue-1',
        severity: 'error',
        issue_type: 'duplicate_card_key_in_group',
        message: 'Duplicate card_key inside mobile group Daily Food: pain_fr',
        excel_file: 'Food_A.xlsx',
        sheet_name: 'Bakery',
        row_number: 3,
        card_key: 'pain_fr',
        field_name: 'card_key',
        suggested_fix: 'Remove one source sheet from this group or change the duplicate card_key.',
        group_id: 'group-a',
        group_name: 'Daily Food'
      },
      {
        issue_id: 'group-issue-2',
        severity: 'error',
        issue_type: 'duplicate_card_key_in_group',
        message: 'Duplicate card_key inside mobile group Daily Food: pain_fr',
        excel_file: 'Food_B.xlsx',
        sheet_name: 'Basics',
        row_number: 9,
        card_key: 'pain_fr',
        field_name: 'card_key',
        suggested_fix: 'Remove one source sheet from this group or change the duplicate card_key.',
        group_id: 'group-a',
        group_name: 'Daily Food'
      },
      {
        issue_id: 'group-issue-3',
        severity: 'error',
        issue_type: 'duplicate_card_key_in_group',
        message: 'Duplicate card_key inside mobile group Review Set: pain_fr',
        excel_file: 'Review_A.xlsx',
        sheet_name: 'Bakery',
        row_number: 5,
        card_key: 'pain_fr',
        field_name: 'card_key',
        suggested_fix: 'Remove one source sheet from this group or change the duplicate card_key.',
        group_id: 'group-b',
        group_name: 'Review Set'
      },
      {
        issue_id: 'group-issue-4',
        severity: 'error',
        issue_type: 'duplicate_card_key_in_group',
        message: 'Duplicate card_key inside mobile group Review Set: pain_fr',
        excel_file: 'Review_B.xlsx',
        sheet_name: 'Basics',
        row_number: 11,
        card_key: 'pain_fr',
        field_name: 'card_key',
        suggested_fix: 'Remove one source sheet from this group or change the duplicate card_key.',
        group_id: 'group-b',
        group_name: 'Review Set'
      }
    ],
    duplicate_card_keys: [
      {
        card_key: 'pain_fr',
        issue_type: 'duplicate_card_key_in_group',
        severity: 'error',
        group_id: 'group-a',
        group_name: 'Daily Food',
        locations: [
          { excel_file: 'Food_A.xlsx', sheet_name: 'Bakery', row_number: 3 },
          { excel_file: 'Food_B.xlsx', sheet_name: 'Basics', row_number: 9 }
        ]
      },
      {
        card_key: 'pain_fr',
        issue_type: 'duplicate_card_key_in_group',
        severity: 'error',
        group_id: 'group-b',
        group_name: 'Review Set',
        locations: [
          { excel_file: 'Review_A.xlsx', sheet_name: 'Bakery', row_number: 5 },
          { excel_file: 'Review_B.xlsx', sheet_name: 'Basics', row_number: 11 }
        ]
      }
    ],
    available_filters: {
      severities: ['error'],
      excel_files: ['Food_A.xlsx', 'Food_B.xlsx', 'Review_A.xlsx', 'Review_B.xlsx'],
      sheet_names: ['Bakery', 'Basics']
    },
    filtered_issue_count: 4
  }

  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/validation/report') {
        return {
          ok: true,
          json: async () => groupDuplicateReport
        }
      }

      return {
        ok: true,
        json: async () => healthResponse
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByText('Daily Food')).toBeInTheDocument()
  expect(screen.getByText('Review Set')).toBeInTheDocument()
  expect(screen.getAllByText('Food_A.xlsx / Bakery / Row 3').length).toBeGreaterThan(0)
  expect(screen.getAllByText('Review_B.xlsx / Basics / Row 11').length).toBeGreaterThan(0)
})

test('keeps build available for warning-only validation reports with build payloads', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/validation/report') {
        return {
          ok: true,
          json: async () => ({
            ...emptyValidationReport,
            validation_run_id: 'run_warning',
            import_plan_id: '7a0f8d08-0401-4a28-9a44-2c573ec61a47',
            status: 'passed',
            summary: {
              error_count: 0,
              warning_count: 1,
              info_count: 0,
              blocking_error_count: 0,
              build_allowed: true
            },
            issues: [
              {
                issue_id: 'warning-1',
                severity: 'warning',
                issue_type: 'missing_audio_warning',
                message: 'Referenced audio file is missing: chat.mp3',
                excel_file: 'Animals.xlsx',
                sheet_name: 'Pets',
                row_number: 2,
                card_key: 'chat_fr',
                field_name: 'word_audio',
                suggested_fix: 'Add the exact referenced audio file.'
              }
            ],
            available_filters: {
              severities: ['warning'],
              excel_files: ['Animals.xlsx'],
              sheet_names: ['Pets']
            },
            filtered_issue_count: 1,
            build_request: {
              library_id: 'default',
              library_name: 'Warning Only Library',
              groups: [
                {
                  group_id: 'animals',
                  name: 'Animals',
                  sort_order: 1,
                  card_keys: ['chat_fr']
                }
              ],
              cards: [
                {
                  card_key: 'chat_fr',
                  french_word: 'chat',
                  gender: 'm',
                  initial_familiarity: 0,
                  media_assets: []
                }
              ]
            }
          })
        }
      }

      return {
        ok: true,
        json: async () => healthResponse
      }
    })
  )

  render(<App />)
  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))

  expect(await screen.findByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Build Library' })).toBeEnabled()
})

test('refreshes the health status on demand', async () => {
  render(<App />)

  await waitFor(() => {
    expect(fetch).toHaveBeenCalledWith('/api/health')
  })
  const callsBeforeRefresh = vi.mocked(fetch).mock.calls.length

  fireEvent.click(screen.getByRole('button', { name: 'Refresh Status' }))

  await waitFor(() => {
    expect(fetch).toHaveBeenCalledTimes(callsBeforeRefresh + 1)
  })
})

test('uploads Excel files from the Import Library workspace', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      return {
        ok: true,
        json: async () => ({
          upload_batch_id: 'excel_123',
          total_files: 1,
          total_sheets: 2,
          total_rows: 3,
          media_references: [
            {
              media_type: 'image',
              media_filename: 'chat.jpg',
              source_excel_file: 'nouns.xlsx',
              source_sheet_name: 'Animals',
              source_row_number: 2,
              field_name: 'image1',
              card_key: 'chat_fr'
            }
          ],
          files: [
            {
              file_name: 'nouns.xlsx',
              stored_path: 'uploads/excel/excel_123/nouns.xlsx',
              error: null,
              sheets: [
                {
                  sheet_name: 'Animals',
                  row_count: 2,
                  media_reference_count: 1,
                  card_key_references: [
                    { card_key: 'chat_fr', source_row_number: 2 },
                    { card_key: 'chien_fr', source_row_number: 3 }
                  ]
                },
                {
                  sheet_name: 'Food',
                  row_count: 1,
                  media_reference_count: 0,
                  card_key_references: [{ card_key: 'pain_fr', source_row_number: 2 }]
                }
              ]
            }
          ]
        })
      }
    })
  )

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
  const sourceSheetsTable = screen.getByRole('table', { name: 'Uploaded Excel source sheets' })
  expect(within(sourceSheetsTable).getByText('Animals')).toBeInTheDocument()
  expect(within(sourceSheetsTable).getByText('Food')).toBeInTheDocument()
  const workbookCells = screen
    .getAllByText('nouns.xlsx')
    .filter((element) => element.tagName === 'TH')
  expect(workbookCells).toHaveLength(1)
  expect(workbookCells[0]).toHaveAttribute('rowspan', '2')
})

test('uploads resources and renders missing media warnings', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      if (url === '/api/import/excel-files') {
        return {
          ok: true,
          json: async () => ({
            upload_batch_id: 'excel_123',
            total_files: 1,
            total_sheets: 1,
            total_rows: 1,
            media_references: [
              {
                media_type: 'audio',
                media_filename: 'missing.mp3',
                source_excel_file: 'nouns.xlsx',
                source_sheet_name: 'Animals',
                source_row_number: 2,
                field_name: 'word_audio',
                card_key: 'chat_fr'
              }
            ],
            files: [
              {
                file_name: 'nouns.xlsx',
                stored_path: 'uploads/excel/excel_123/nouns.xlsx',
                error: null,
                sheets: [
                  {
                    sheet_name: 'Animals',
                    row_count: 1,
                    media_reference_count: 1,
                    card_key_references: [{ card_key: 'chat_fr', source_row_number: 2 }]
                  }
                ]
              }
            ]
          })
        }
      }

      return {
        ok: true,
        json: async () => ({
          upload_batch_id: 'resources_123',
          image_count: 0,
          audio_count: 0,
          zip_count: 1,
          ignored_files: [],
          assets: [],
          invalid_media_errors: [],
          missing_media_warnings: [
            {
              severity: 'warning',
              issue_type: 'missing_audio_warning',
              message: 'Referenced audio file is missing: missing.mp3',
              excel_file: 'nouns.xlsx',
              sheet_name: 'Animals',
              row_number: 2,
              card_key: 'chat_fr',
              field_name: 'word_audio',
              media_filename: 'missing.mp3',
              suggested_fix: 'Add the exact referenced media filename or update the Excel cell.'
            }
          ],
          unreferenced_media_infos: [
            {
              severity: 'info',
              issue_type: 'unreferenced_media_info',
              message: 'Imported media is not referenced by the current Excel selection: unused.webp',
              excel_file: null,
              sheet_name: null,
              row_number: null,
              card_key: null,
              field_name: null,
              media_filename: 'unused.webp',
              suggested_fix: 'Leave it for future rows, or remove it from the selected media resources.'
            }
          ]
        })
      }
    })
  )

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

  const resourceZip = new File(['zip'], 'resources.zip', { type: 'application/zip' })
  Object.defineProperty(resourceZip, 'webkitRelativePath', {
    value: 'packs/resources.zip'
  })

  fireEvent.change(screen.getByLabelText('Resource ZIP'), {
    target: {
      files: [resourceZip]
    }
  })

  expect(await screen.findByText('Resources scanned')).toBeInTheDocument()
  expect(screen.getByText('missing.mp3')).toBeInTheDocument()
  expect(screen.getByText('unused.webp')).toBeInTheDocument()
  expect(screen.getByText('word_audio')).toBeInTheDocument()
  const resourceCall = vi
    .mocked(fetch)
    .mock.calls.find(([input]) => String(input) === '/api/import/resources')
  expect(resourceCall?.[1]).toEqual(expect.objectContaining({ method: 'POST' }))
  const resourceBody = resourceCall?.[1]?.body
  expect(resourceBody).toBeInstanceOf(FormData)
  expect((resourceBody as FormData).getAll('files')[0]).toEqual(
    expect.objectContaining({ name: 'packs/resources.zip' })
  )
})

test('drags a source sheet into a mobile group and updates sheet usage', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      const url = String(input)
      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      return {
        ok: true,
        json: async () => ({
          upload_batch_id: 'excel_456',
          total_files: 1,
          total_sheets: 2,
          total_rows: 3,
          media_references: [],
          files: [
            {
              file_name: 'nouns.xlsx',
              stored_path: 'uploads/excel/excel_456/nouns.xlsx',
              error: null,
              sheets: [
                {
                  sheet_name: 'Animals',
                  row_count: 2,
                  media_reference_count: 0,
                  card_key_references: [
                    { card_key: 'chat_fr', source_row_number: 2 },
                    { card_key: 'chien_fr', source_row_number: 3 }
                  ]
                },
                {
                  sheet_name: 'Food',
                  row_count: 1,
                  media_reference_count: 0,
                  card_key_references: [{ card_key: 'pain_fr', source_row_number: 2 }]
                }
              ]
            }
          ]
        })
      }
    })
  )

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

  const sourceSheet = await screen.findByLabelText('Source sheet Animals from nouns.xlsx')
  expect(screen.getByText('Sheet to Mobile Group Builder')).toBeInTheDocument()
  const firstGroup = screen.getByLabelText('Mobile Group 1: Group 1')
  const dataTransfer = createDataTransfer()

  fireEvent.dragStart(sourceSheet, { dataTransfer })
  fireEvent.drop(firstGroup, { dataTransfer })

  expect(await screen.findByLabelText('Mobile Group 1: Animals')).toBeInTheDocument()
  expect(screen.getByText('Used in: Group 1: Animals')).toBeInTheDocument()
  expect(screen.getByText('2 cards')).toBeInTheDocument()
})

test('prevents adding the same source sheet twice to one group', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      if (String(input) === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      return {
        ok: true,
        json: async () => ({
          upload_batch_id: 'excel_789',
          total_files: 1,
          total_sheets: 1,
          total_rows: 1,
          media_references: [],
          files: [
            {
              file_name: 'nouns.xlsx',
              stored_path: 'uploads/excel/excel_789/nouns.xlsx',
              error: null,
              sheets: [
                {
                  sheet_name: 'Animals',
                  row_count: 1,
                  media_reference_count: 0,
                  card_key_references: [{ card_key: 'chat_fr', source_row_number: 2 }]
                }
              ]
            }
          ]
        })
      }
    })
  )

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

  await screen.findByLabelText('Source sheet Animals from nouns.xlsx')
  expect(screen.getByText('Sheet to Mobile Group Builder')).toBeInTheDocument()
  fireEvent.click(screen.getByRole('button', { name: 'Add to Group 1' }))

  expect(screen.getByRole('button', { name: 'Already in target' })).toBeDisabled()
  const firstGroup = screen.getByLabelText('Mobile Group 1: Animals')
  expect(within(firstGroup).getAllByRole('listitem')).toHaveLength(1)
})

test('flags duplicate card keys inside one mobile group', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      if (String(input) === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      return {
        ok: true,
        json: async () => ({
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
        })
      }
    })
  )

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

  const animalsDuplicateRow = await screen.findByLabelText(
    'Source sheet Animals from nouns-a.xlsx'
  )
  const petsDuplicateRow = await screen.findByLabelText('Source sheet Pets from nouns-b.xlsx')
  expect(screen.getByText('Sheet to Mobile Group Builder')).toBeInTheDocument()
  fireEvent.click(within(animalsDuplicateRow).getByRole('button', { name: 'Add to Group 1' }))
  fireEvent.click(within(petsDuplicateRow).getByRole('button', { name: 'Add to Animals' }))

  expect(screen.getByText('Build blocked')).toBeInTheDocument()
  expect(screen.getByLabelText('duplicate_card_key_in_group chat_fr')).toBeInTheDocument()
  expect(screen.getByText('nouns-a.xlsx / Animals / Row 2')).toBeInTheDocument()
  expect(screen.getByText('nouns-b.xlsx / Pets / Row 8')).toBeInTheDocument()
})

test('allows source sheet copies across groups and sheet order changes inside a group', async () => {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL) => {
      if (String(input) === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      return {
        ok: true,
        json: async () => ({
          upload_batch_id: 'excel_reorder',
          total_files: 1,
          total_sheets: 2,
          total_rows: 3,
          media_references: [],
          files: [
            {
              file_name: 'nouns.xlsx',
              stored_path: 'uploads/excel/excel_reorder/nouns.xlsx',
              error: null,
              sheets: [
                {
                  sheet_name: 'Animals',
                  row_count: 2,
                  media_reference_count: 0,
                  card_key_references: [
                    { card_key: 'chat_fr', source_row_number: 2 },
                    { card_key: 'chien_fr', source_row_number: 3 }
                  ]
                },
                {
                  sheet_name: 'Food',
                  row_count: 1,
                  media_reference_count: 0,
                  card_key_references: [{ card_key: 'pain_fr', source_row_number: 2 }]
                }
              ]
            }
          ]
        })
      }
    })
  )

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

  const animalsRow = await screen.findByLabelText('Source sheet Animals from nouns.xlsx')
  const foodRow = await screen.findByLabelText('Source sheet Food from nouns.xlsx')
  expect(screen.getByText('Sheet to Mobile Group Builder')).toBeInTheDocument()
  fireEvent.click(within(animalsRow).getByRole('button', { name: 'Add to Group 1' }))
  fireEvent.click(within(foodRow).getByRole('button', { name: 'Add to Animals' }))

  const firstGroup = screen.getByLabelText('Mobile Group 1: Animals')
  const firstGroupItems = within(firstGroup).getAllByRole('listitem')
  expect(within(firstGroupItems[0]).getByText('Animals')).toBeInTheDocument()
  expect(within(firstGroupItems[1]).getByText('Food')).toBeInTheDocument()

  fireEvent.click(within(firstGroupItems[1]).getByRole('button', { name: 'Up' }))
  const reorderedItems = within(firstGroup).getAllByRole('listitem')
  expect(within(reorderedItems[0]).getByText('Food')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Add Mobile Group' }))
  fireEvent.change(screen.getByLabelText('Target mobile group'), {
    target: { value: 'group-2' }
  })
  fireEvent.click(screen.getAllByRole('button', { name: 'Add to Group 2' })[0])

  expect(screen.getByText('Used in: Group 1: Food, Group 2: Animals')).toBeInTheDocument()
})

const adminUsersResponse = {
  allow_mobile_registration: true,
  active_device_limit: 3,
  users: [
    {
      id: 'user-1',
      username: 'marie',
      display_name: 'Marie Curie',
      is_active: true,
      created_at: '2026-05-12T03:00:00.000Z',
      updated_at: '2026-05-12T03:00:00.000Z',
      active_device_count: 1,
      total_device_count: 1,
      sync_summary: {
        last_sync_at: '2026-05-12T03:15:00.000Z',
        successful_sync_count: 2,
        failed_sync_count: 0
      }
    }
  ]
}

const adminDevicesResponse = {
  active_device_limit: 3,
  devices: [
    {
      id: 'device-record-1',
      user_id: 'user-1',
      username: 'marie',
      display_name: 'Marie Curie',
      device_name: "Marie's iPhone",
      platform: 'ios',
      device_id_short: 'ipho...e-13',
      last_seen_at: '2026-05-12T03:15:00.000Z',
      session_expires_at: '2026-06-11T03:15:00.000Z',
      status: 'active'
    }
  ]
}

function stubAdminFetch() {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = String(input)
      const method = init?.method ?? 'GET'
      if (isAdminSessionRequest(input, init)) {
        return adminSessionJsonResponse()
      }

      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      if (url === '/api/admin/users' && method === 'GET') {
        return {
          ok: true,
          json: async () => adminUsersResponse
        }
      }

      if (url === '/api/admin/session' && method === 'GET') {
        return {
          ok: true,
          json: async () => ({
            status: 'ready',
            session_token: 'admin-session-test',
            csrf_token: 'admin-session-test',
            access: 'localhost_admin_session'
          })
        }
      }

      if (url === '/api/admin/devices' && method === 'GET') {
        return {
          ok: true,
          json: async () => adminDevicesResponse
        }
      }

      if (url === '/api/admin/users' && method === 'POST') {
        return {
          ok: true,
          json: async () => ({
            ...adminUsersResponse.users[0],
            id: 'user-2',
            username: 'luc',
            display_name: 'Luc Martin',
            active_device_count: 0,
            total_device_count: 0,
            sync_summary: {
              last_sync_at: null,
              successful_sync_count: 0,
              failed_sync_count: 0
            }
          })
        }
      }

      if (url === '/api/admin/users/user-1' && method === 'PATCH') {
        const body =
          typeof init?.body === 'string'
            ? (JSON.parse(init.body) as { display_name?: string; is_active?: boolean })
            : {}
        return {
          ok: true,
          json: async () => ({
            ...adminUsersResponse.users[0],
            display_name: body.display_name ?? adminUsersResponse.users[0].display_name,
            is_active: body.is_active ?? adminUsersResponse.users[0].is_active,
            active_device_count:
              body.is_active === false ? 0 : adminUsersResponse.users[0].active_device_count
          })
        }
      }

      if (url === '/api/admin/settings/mobile-registration' && method === 'PUT') {
        return {
          ok: true,
          json: async () => ({ allow_mobile_registration: false })
        }
      }

      if (url === '/api/admin/users/user-1/reset-password' && method === 'POST') {
        return {
          ok: true,
          json: async () => ({ status: 'password_reset' })
        }
      }

      if (url === '/api/admin/devices/device-record-1/force-logout' && method === 'POST') {
        return {
          ok: true,
          json: async () => ({ status: 'logged_out' })
        }
      }

      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${method} ${url}` })
      }
    })
  )
}

test('renders W15 user management and creates users without exposing passwords', async () => {
  stubAdminFetch()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))

  expect(await screen.findByRole('heading', { name: 'Account Directory' })).toBeInTheDocument()
  expect(screen.getByText('Active devices: 1 / 3')).toBeInTheDocument()
  expect(screen.getByDisplayValue('Marie Curie')).toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Username'), { target: { value: 'luc' } })
  fireEvent.change(screen.getByLabelText('Display name'), { target: { value: 'Luc Martin' } })
  fireEvent.change(screen.getByLabelText('Initial password'), {
    target: { value: 'NouvellePass9!' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Create User' }))

  expect(await screen.findByText('User created.')).toBeInTheDocument()
  expect(screen.queryByText('NouvellePass9!')).not.toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/admin/users',
    expect.objectContaining({
      body: JSON.stringify({
        username: 'luc',
        display_name: 'Luc Martin',
        password: 'NouvellePass9!'
      }),
      method: 'POST'
    })
  )
})

test('edits W15 user display names and deactivates accounts', async () => {
  stubAdminFetch()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))
  const displayNameInput = await screen.findByLabelText('Display name for marie')
  fireEvent.change(displayNameInput, { target: { value: 'Marie Lab' } })
  fireEvent.click(screen.getByRole('button', { name: 'Save' }))

  expect(await screen.findByText('Display name updated.')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/admin/users/user-1',
    expect.objectContaining({
      body: JSON.stringify({ display_name: 'Marie Lab' }),
      method: 'PATCH'
    })
  )

  fireEvent.click(screen.getByRole('button', { name: 'Deactivate' }))

  expect(await screen.findByText('User deactivated.')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/admin/users/user-1',
    expect.objectContaining({
      body: JSON.stringify({ is_active: false }),
      method: 'PATCH'
    })
  )
  expect(screen.getByText('Inactive')).toBeInTheDocument()
  expect(screen.getByText('Active devices: 0 / 3')).toBeInTheDocument()
})

test('toggles mobile registration from the W15 users view', async () => {
  stubAdminFetch()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))
  const toggle = await screen.findByRole('switch', { name: 'Allow mobile registration' })
  fireEvent.click(toggle)

  expect(await screen.findByText('Mobile registration disabled.')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/admin/settings/mobile-registration',
    expect.objectContaining({
      body: JSON.stringify({ allow_mobile_registration: false }),
      method: 'PUT'
    })
  )
})

test('resets a password without rendering the secret back to the page', async () => {
  stubAdminFetch()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))
  fireEvent.click(await screen.findByRole('button', { name: 'Reset Password for marie' }))
  fireEvent.change(screen.getByLabelText('New password for marie'), {
    target: { value: 'NouveauPass9!' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Confirm Password Reset' }))

  expect(await screen.findByText('Password reset.')).toBeInTheDocument()
  expect(screen.queryByText('NouveauPass9!')).not.toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/admin/users/user-1/reset-password',
    expect.objectContaining({
      body: JSON.stringify({ password: 'NouveauPass9!' }),
      method: 'POST'
    })
  )
})

test('renders W15 device management and force logs out an active device', async () => {
  stubAdminFetch()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Devices' }))

  expect(await screen.findByRole('heading', { name: 'Device Sessions' })).toBeInTheDocument()
  expect(screen.getByText("Marie's iPhone")).toBeInTheDocument()
  expect(screen.getByText('ipho...e-13')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: "Force Logout Marie's iPhone" }))

  expect(await screen.findByText('Device logged out.')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/admin/devices/device-record-1/force-logout',
    expect.objectContaining({ method: 'POST' })
  )
})

const backupStatusResponse = {
  data_dir: 'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer',
  database_path: 'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer\\server.sqlite',
  backup_dir: 'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer\\backups',
  restore_confirmation: 'RESTORE LOCAL DATA',
  max_restore_upload_bytes: 1024 * 1024 * 1024,
  restorable_roots: ['server.sqlite', 'import_plans', 'libraries', 'media', 'bundles', 'settings'],
  backups: [
    {
      file_name: 'french_vocab_backup_20260512_032200_abcd.zip',
      file_path:
        'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer\\backups\\french_vocab_backup_20260512_032200_abcd.zip',
      size_bytes: 4096,
      created_at: '2026-05-12T03:22:00.000Z',
      download_url: '/api/backups/french_vocab_backup_20260512_032200_abcd.zip'
    }
  ]
}

function stubBackupFetch() {
  vi.stubGlobal(
    'fetch',
    vi.fn(async (input: RequestInfo | URL, init?: RequestInit) => {
      const url = String(input)
      const method = init?.method ?? 'GET'

      if (isAdminSessionRequest(input, init)) {
        return adminSessionJsonResponse()
      }

      if (url === '/api/health') {
        return {
          ok: true,
          json: async () => healthResponse
        }
      }

      if (url === '/api/backups/status' && method === 'GET') {
        return {
          ok: true,
          json: async () => backupStatusResponse
        }
      }

      if (url === '/api/backups' && method === 'POST') {
        return {
          ok: true,
          json: async () => ({
            status: 'created',
            backup: {
              file_name: 'french_vocab_backup_20260512_033000_w18.zip',
              file_path:
                'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer\\backups\\french_vocab_backup_20260512_033000_w18.zip',
              size_bytes: 8192,
              created_at: '2026-05-12T03:30:00.000Z',
              download_url: '/api/backups/french_vocab_backup_20260512_033000_w18.zip'
            }
          })
        }
      }

      if (url === '/api/backups/restore' && method === 'POST') {
        return {
          ok: true,
          json: async () => ({
            status: 'restored',
            restored_paths: ['server.sqlite', 'import_plans']
          })
        }
      }

      return {
        ok: false,
        status: 404,
        json: async () => ({ detail: `Unhandled ${method} ${url}` })
      }
    })
  )
}

test('renders W18 backup status and creates a downloadable backup', async () => {
  stubBackupFetch()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Backups' }))

  expect(
    await screen.findByRole('heading', { level: 1, name: 'Backup and Restore' })
  ).toBeInTheDocument()
  const backupWorkspace = screen.getByLabelText('Backup and restore')
  expect(
    within(backupWorkspace).getByRole('heading', {
      level: 3,
      name: 'Local Backup Status'
    })
  ).toBeInTheDocument()
  expect(
    within(backupWorkspace).queryByRole('heading', {
      level: 3,
      name: 'Backup and Restore'
    })
  ).not.toBeInTheDocument()
  expect(screen.getByText(backupStatusResponse.data_dir)).toBeInTheDocument()
  expect(screen.getByText('french_vocab_backup_20260512_032200_abcd.zip')).toBeInTheDocument()
  expect(screen.getByRole('link', { name: 'Download backup' })).toHaveAttribute(
    'href',
    '/api/backups/french_vocab_backup_20260512_032200_abcd.zip'
  )

  fireEvent.click(screen.getByRole('button', { name: 'Create Backup' }))

  expect(await screen.findByText('Backup created.')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/backups',
    expect.objectContaining({ method: 'POST' })
  )
})

test('requires a W18 backup file and exact restore confirmation before restore', async () => {
  stubBackupFetch()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Backups' }))
  expect(
    await screen.findByRole('heading', { level: 1, name: 'Backup and Restore' })
  ).toBeInTheDocument()
  expect(await screen.findByText('Backup status loaded')).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Restore Backup' })).toBeDisabled()

  const backupFileInput = screen.getByLabelText('Backup ZIP file') as HTMLInputElement
  Object.defineProperty(backupFileInput, 'files', {
    configurable: true,
    value: [new File(['zip'], 'backup.zip', { type: 'application/zip' })]
  })
  fireEvent.change(backupFileInput)
  expect(await screen.findByText('backup.zip')).toBeInTheDocument()
  fireEvent.change(screen.getByLabelText('Restore confirmation'), {
    target: { value: 'RESTORE' }
  })
  expect(screen.getByRole('button', { name: 'Restore Backup' })).toBeDisabled()

  fireEvent.change(screen.getByLabelText('Restore confirmation'), {
    target: { value: 'RESTORE LOCAL DATA' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Restore Backup' }))

  expect(await screen.findByText('Backup restored.')).toBeInTheDocument()
  expect(fetch).toHaveBeenCalledWith(
    '/api/backups/restore',
    expect.objectContaining({
      body: expect.any(FormData),
      method: 'POST'
    })
  )
})
