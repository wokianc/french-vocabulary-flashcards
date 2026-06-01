import { adminJson, publicJson } from '../../lib/apiClient'

export type ValidationSeverity = 'error' | 'warning' | 'info'

export type ValidationIssue = {
  issue_id: string
  severity: ValidationSeverity
  issue_type: string
  message: string
  excel_file: string | null
  sheet_name: string | null
  row_number: number | null
  card_key: string | null
  field_name: string | null
  suggested_fix: string | null
  group_id: string | null
  group_name: string | null
}

export type DuplicateCardKeyLocation = {
  excel_file: string
  sheet_name: string
  row_number: number
}

export type DuplicateCardKeyGroup = {
  card_key: string
  issue_type: 'duplicate_card_key_global' | 'duplicate_card_key_in_group'
  severity: 'error'
  group_id: string | null
  group_name: string | null
  locations: DuplicateCardKeyLocation[]
}

export type ValidationReport = {
  validation_run_id: string | null
  import_plan_id: string | null
  status: 'not_started' | 'pending' | 'running' | 'passed' | 'failed'
  summary: {
    error_count: number
    warning_count: number
    info_count: number
    blocking_error_count: number
    build_allowed: boolean
  }
  issues: ValidationIssue[]
  duplicate_card_keys: DuplicateCardKeyGroup[]
  available_filters: {
    severities: ValidationSeverity[]
    excel_files: string[]
    sheet_names: string[]
  }
  filtered_issue_count: number
  created_at: string | null
  build_request?: Partial<LibraryBuildRequest>
}

export type LibraryBuildRequest = {
  library_id: string
  library_name: string
  validation_error_count: number
  validation_warning_count: number
  validation_info_count: number
  groups: Array<Record<string, unknown>>
  cards: Array<Record<string, unknown>>
}

export type LibraryBuildResponse = {
  library_id: string
  version: string
  manifest: {
    library_id: string
    library_name: string
    version: string
    created_at: string
    group_count: number
    card_count: number
    asset_count: number
    bundle_size_bytes: number
    bundle_sha256: string
    bundle_url: string
    format_version: string
    content_database: string
  }
  bundle_path: string
  bundle_size_bytes: number
  bundle_sha256: string
  warnings: Array<Record<string, unknown>>
}

export async function getValidationReport(): Promise<ValidationReport> {
  return publicJson<ValidationReport>('/api/validation/report')
}

export async function buildLibrary(
  report: ValidationReport,
  source: 'auto' | 'import-plan' | 'report-request' = 'auto'
): Promise<LibraryBuildResponse> {
  if (source !== 'report-request' && report.import_plan_id) {
    return buildLibraryFromImportPlan(report.import_plan_id)
  }

  const request = buildRequestFromReport(report)
  return adminJson<LibraryBuildResponse>('/api/library/build', {
    method: 'POST',
    body: JSON.stringify(request)
  })
}

export async function buildLibraryFromImportPlan(
  importPlanId: string
): Promise<LibraryBuildResponse> {
  return adminJson<LibraryBuildResponse>('/api/library/build-from-import-plan', {
    method: 'POST',
    body: JSON.stringify({ import_plan_id: importPlanId })
  })
}

export function hasLibraryBuildRequest(report: ValidationReport): boolean {
  const request = report.build_request
  return (
    Array.isArray(request?.groups) &&
    request.groups.length > 0 &&
    Array.isArray(request?.cards) &&
    request.cards.length > 0
  )
}

function buildRequestFromReport(report: ValidationReport): LibraryBuildRequest {
  const provided = report.build_request ?? {}
  if (!hasLibraryBuildRequest(report)) {
    throw new Error('Build request payload is not available for this validation run.')
  }
  return {
    library_id: provided.library_id ?? 'default',
    library_name: provided.library_name ?? 'Default French Library',
    validation_error_count:
      provided.validation_error_count ?? report.summary.error_count,
    validation_warning_count:
      provided.validation_warning_count ?? report.summary.warning_count,
    validation_info_count:
      provided.validation_info_count ?? report.summary.info_count,
    groups: provided.groups ?? [],
    cards: provided.cards ?? []
  }
}
