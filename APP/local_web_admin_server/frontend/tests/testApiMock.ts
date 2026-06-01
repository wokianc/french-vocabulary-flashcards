import { vi } from 'vitest'

type RouteValue =
  | Response
  | unknown
  | ((
      input: RequestInfo | URL,
      init: RequestInit | undefined
    ) => Promise<Response | unknown> | Response | unknown)

export const runtimeLimitsResponse = {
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

export const healthResponse = {
  status: 'ok',
  server_name: 'French Vocabulary Local Server',
  version: '0.1.0-w20',
  library_version: '20260512T101500Z_ab12cd34',
  time: '2026-05-13T12:20:00.000Z',
  data_dir: 'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer',
  api_base_path: '/api',
  local_url: 'http://127.0.0.1:8765',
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

export const dashboardResponse = {
  server: {
    status: 'ok',
    server_name: 'French Vocabulary Local Server',
    version: '0.1.0-w16',
    local_url: 'http://127.0.0.1:8765',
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

export const logsResponse = {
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

export const validationReportResponse = {
  validation_run_id: 'run_w10',
  import_plan_id: '7a0f8d08-0401-4a28-9a44-2c573ec61a47',
  status: 'failed',
  summary: {
    error_count: 2,
    warning_count: 1,
    info_count: 1,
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
    },
    {
      issue_id: 'issue-4',
      severity: 'info',
      issue_type: 'unreferenced_media_info',
      message: 'Media file is not referenced by the selected workbooks: unused.png',
      excel_file: null,
      sheet_name: null,
      row_number: null,
      card_key: null,
      field_name: null,
      suggested_fix: 'Remove it or reference it from Excel.',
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
    severities: ['error', 'warning', 'info'],
    excel_files: ['Animals_A.xlsx', 'Animals_B.xlsx'],
    sheet_names: ['Pets', 'Common']
  },
  filtered_issue_count: 4,
  created_at: '2026-05-12T03:22:00.000Z'
}

export const warningOnlyValidationReport = {
  ...validationReportResponse,
  validation_run_id: 'run_warning_only',
  import_plan_id: null,
  status: 'passed',
  summary: {
    error_count: 0,
    warning_count: 1,
    info_count: 1,
    blocking_error_count: 0,
    build_allowed: true
  },
  issues: validationReportResponse.issues.filter((issue) => issue.severity !== 'error'),
  duplicate_card_keys: [],
  filtered_issue_count: 2
}

export const buildableValidationReport = {
  ...warningOnlyValidationReport,
  build_request: {
    library_id: 'default',
    library_name: 'Warning Only Library',
    groups: [
      {
        group_id: 'group-food',
        name: 'Daily Food',
        sort_order: 1,
        card_keys: ['pain_fr']
      }
    ],
    cards: [
      {
        card_key: 'pain_fr',
        french_word: 'pain',
        gender: 'm',
        zh_translation: 'bread',
        en_translation: 'bread',
        initial_familiarity: 0,
        source_excel_file: 'Nouns_A.xlsx',
        source_sheet_name: 'Food',
        source_row_number: 2,
        media_assets: []
      }
    ]
  }
}

export const importPlanBuildableValidationReport = {
  ...warningOnlyValidationReport,
  import_plan_id: '7a0f8d08-0401-4a28-9a44-2c573ec61a47'
}

export const emptyValidationReport = {
  validation_run_id: null,
  import_plan_id: null,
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

export const excelUploadResponse = {
  upload_batch_id: 'excel_batch_1',
  total_files: 1,
  total_sheets: 2,
  total_rows: 3,
  media_references: [
    {
      media_type: 'audio',
      media_filename: 'chat.mp3',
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
      stored_path: 'uploads/excel/excel_batch_1/nouns.xlsx',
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
}

export const resourceUploadResponse = {
  upload_batch_id: 'resource_batch_1',
  assets: [
    {
      file_name: 'chat.png',
      relative_path: 'images/chat.png',
      stored_path: 'media/images/chat.png',
      media_type: 'image',
      source_type: 'folder',
      size_bytes: 1024,
      sha256: 'image-sha'
    }
  ],
  ignored_files: [],
  invalid_media_errors: [],
  missing_media_warnings: [
    {
      severity: 'warning',
      issue_type: 'missing_audio_warning',
      message: 'Referenced audio file is missing: chat.mp3',
      excel_file: 'nouns.xlsx',
      sheet_name: 'Animals',
      row_number: 2,
      card_key: 'chat_fr',
      field_name: 'word_audio',
      media_filename: 'chat.mp3',
      suggested_fix: 'Add chat.mp3 to the resource folder.'
    }
  ],
  unreferenced_media_infos: [],
  image_count: 1,
  audio_count: 0,
  zip_count: 0
}

export const savedImportPlanSummary = {
  plan_id: '7a0f8d08-0401-4a28-9a44-2c573ec61a47',
  plan_name: 'Daily Food Plan',
  created_at: '2026-05-12T03:20:00Z',
  updated_at: '2026-05-12T03:25:00Z',
  group_count: 1,
  source_sheet_count: 1
}

export const savedImportPlan = {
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

export const libraryBuildResponse = {
  library_id: 'default',
  version: '20260513T140000Z_abcd1234',
  manifest: {
    library_id: 'default',
    library_name: 'Warning Only Library',
    version: '20260513T140000Z_abcd1234',
    created_at: '2026-05-13T14:00:00.000Z',
    group_count: 1,
    card_count: 1,
    asset_count: 0,
    bundle_size_bytes: 4096,
    bundle_sha256: 'a'.repeat(64),
    bundle_url: '/api/library/bundle',
    format_version: '1',
    content_database: 'content.sqlite'
  },
  bundle_path: 'libraries/default/20260513T140000Z_abcd1234/library_bundle.zip',
  bundle_size_bytes: 4096,
  bundle_sha256: 'a'.repeat(64),
  warnings: []
}

export const adminUsersResponse = {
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

export const adminDevicesResponse = {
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

export const backupStatusResponse = {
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

export function installApiMock(overrides: Record<string, RouteValue> = {}) {
  const routes: Record<string, RouteValue> = {
    'GET /api/health': healthResponse,
    'GET /api/server/dashboard': dashboardResponse,
    'GET /api/server/logs': logsResponse,
    'GET /api/validation/report': validationReportResponse,
    'POST /api/library/build': libraryBuildResponse,
    'POST /api/import/excel-files': excelUploadResponse,
    'POST /api/import/resources': resourceUploadResponse,
    'GET /api/import-plans': { plans: [savedImportPlanSummary] },
    [`GET /api/import-plans/${savedImportPlanSummary.plan_id}`]: savedImportPlan,
    'POST /api/import-plans': (_input: RequestInfo | URL, init: RequestInit | undefined) => ({
      ...savedImportPlan,
      plan_name: requestJson(init).plan_name ?? savedImportPlan.plan_name
    }),
    [`PUT /api/import-plans/${savedImportPlanSummary.plan_id}`]: (
      _input: RequestInfo | URL,
      init: RequestInit | undefined
    ) => ({
      ...savedImportPlan,
      plan_name: requestJson(init).plan_name ?? savedImportPlan.plan_name
    }),
    [`POST /api/import-plans/${savedImportPlanSummary.plan_id}/duplicate`]: {
      ...savedImportPlan,
      plan_id: '9c0f8d08-0401-4a28-9a44-2c573ec61a49',
      plan_name: 'Daily Food Plan Copy'
    },
    [`DELETE /api/import-plans/${savedImportPlanSummary.plan_id}`]: emptyResponse(204),
    'POST /api/import-plans/import-json': {
      ...savedImportPlan,
      plan_id: '8b0f8d08-0401-4a28-9a44-2c573ec61a48',
      plan_name: 'Imported Daily Food'
    },
    'POST /api/library/build-from-import-plan': {
      library_id: 'default',
      version: '20260513T120000Z_feed1234',
      manifest: {
        library_id: 'default',
        library_name: 'Daily Food Plan',
        version: '20260513T120000Z_feed1234',
        created_at: '2026-05-13T12:00:00.000Z',
        group_count: 1,
        card_count: 12,
        asset_count: 4,
        bundle_size_bytes: 2048,
        bundle_sha256: 'abc123',
        bundle_url: '/api/library/bundle',
        format_version: 'w12.content-sqlite.v1',
        content_database: 'content.sqlite'
      },
      bundle_path: 'bundles/default_20260513T120000Z_feed1234.zip',
      bundle_size_bytes: 2048,
      bundle_sha256: 'abc123',
      warnings: []
    },
    'GET /api/admin/users': adminUsersResponse,
    'GET /api/admin/session': {
      status: 'ready',
      session_token: 'admin-session-test',
      csrf_token: 'admin-session-test',
      access: 'localhost_admin_session'
    },
    'GET /api/admin/devices': adminDevicesResponse,
    'POST /api/admin/users': {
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
    },
    'PATCH /api/admin/users/user-1': (
      _input: RequestInfo | URL,
      init: RequestInit | undefined
    ) => ({
      ...adminUsersResponse.users[0],
      display_name:
        typeof requestJson(init).display_name === 'string'
          ? requestJson(init).display_name
          : adminUsersResponse.users[0].display_name,
      is_active:
        typeof requestJson(init).is_active === 'boolean'
          ? requestJson(init).is_active
          : adminUsersResponse.users[0].is_active,
      active_device_count: requestJson(init).is_active === false ? 0 : 1
    }),
    'PUT /api/admin/settings/mobile-registration': {
      allow_mobile_registration: false
    },
    'POST /api/admin/users/user-1/reset-password': {
      status: 'password_reset'
    },
    'POST /api/admin/devices/device-record-1/force-logout': {
      status: 'logged_out'
    },
    'GET /api/backups/status': backupStatusResponse,
    'POST /api/backups': {
      status: 'created',
      backup: {
        file_name: 'french_vocab_backup_20260512_033000_w18.zip',
        file_path:
          'C:\\Users\\Admin\\AppData\\Local\\FrenchVocabLocalServer\\backups\\french_vocab_backup_20260512_033000_w18.zip',
        size_bytes: 8192,
        created_at: '2026-05-12T03:30:00.000Z',
        download_url: '/api/backups/french_vocab_backup_20260512_033000_w18.zip'
      }
    },
    'POST /api/backups/restore': {
      status: 'restored',
      restored_paths: ['server.sqlite', 'import_plans']
    },
    ...overrides
  }

  const fetchMock = vi.fn(
    async (input: RequestInfo | URL, init?: RequestInit): Promise<Response> => {
      const key = routeKey(input, init)
      const route = routes[key]
      if (route === undefined) {
        return jsonResponse({ detail: `Unhandled ${key}` }, 404)
      }
      const value = typeof route === 'function' ? await route(input, init) : route
      return value instanceof Response ? value : jsonResponse(value)
    }
  )

  vi.stubGlobal('fetch', fetchMock)
  return fetchMock
}

export function jsonResponse(payload: unknown, status = 200): Response {
  return new Response(JSON.stringify(payload), {
    headers: { 'Content-Type': 'application/json' },
    status
  })
}

export function emptyResponse(status: number): Response {
  return new Response(null, { status })
}

export function callsTo(fetchMock: ReturnType<typeof installApiMock>, url: string) {
  return fetchMock.mock.calls.filter(([input]) => requestUrl(input) === url)
}

function routeKey(input: RequestInfo | URL, init: RequestInit | undefined): string {
  const method = (init?.method ?? 'GET').toUpperCase()
  return `${method} ${requestUrl(input)}`
}

function requestUrl(input: RequestInfo | URL): string {
  if (input instanceof Request) {
    return input.url
  }
  return String(input)
}

function requestJson(init: RequestInit | undefined): Record<string, unknown> {
  if (typeof init?.body !== 'string') {
    return {}
  }
  try {
    const parsed = JSON.parse(init.body) as unknown
    return parsed && typeof parsed === 'object' && !Array.isArray(parsed)
      ? (parsed as Record<string, unknown>)
      : {}
  } catch {
    return {}
  }
}
