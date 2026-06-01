import { adminFetch } from '../admin/adminFetch'
import { adminJson } from '../../lib/apiClient'
import { responseErrorMessage } from '../../lib/http'

export type ImportPlanPayload = {
  source_excel_files: Array<Record<string, unknown>>
  source_sheets: Array<Record<string, unknown>>
  mobile_groups: Array<{
    group_id?: string
    group_name: string
    sort_order: number
    sheets: Array<Record<string, unknown>>
  }>
  validation_summary?: {
    error_count: number
    warning_count: number
    info_count: number
  }
}

export type SavedImportPlanSummary = {
  plan_id: string
  plan_name: string
  created_at: string
  updated_at: string
  group_count: number
  source_sheet_count: number
}

export type SavedImportPlan = SavedImportPlanSummary & {
  schema_version: number
  payload: ImportPlanPayload
}

export type ImportPlanExportFormat = 'json' | 'xlsx'

export type DownloadableFile = {
  blob: Blob
  filename: string
}

export async function listImportPlans(): Promise<SavedImportPlanSummary[]> {
  const payload = await adminJson<{ plans: SavedImportPlanSummary[] }>(
    '/api/import-plans'
  )
  return payload.plans
}

export async function getImportPlan(planId: string): Promise<SavedImportPlan> {
  return adminJson<SavedImportPlan>(`/api/import-plans/${planId}`)
}

export async function createImportPlan(
  planName: string,
  payload: ImportPlanPayload
): Promise<SavedImportPlan> {
  return writeImportPlan('/api/import-plans', 'POST', planName, payload)
}

export async function updateImportPlan(
  planId: string,
  planName: string,
  payload: ImportPlanPayload
): Promise<SavedImportPlan> {
  return writeImportPlan(`/api/import-plans/${planId}`, 'PUT', planName, payload)
}

export async function duplicateImportPlan(
  planId: string,
  planName?: string
): Promise<SavedImportPlan> {
  return adminJson<SavedImportPlan>(
    `/api/import-plans/${planId}/duplicate`,
    {
      method: 'POST',
      body: JSON.stringify({ plan_name: planName })
    }
  )
}

export async function deleteImportPlan(planId: string): Promise<void> {
  await adminJson<Record<string, unknown>>(`/api/import-plans/${planId}`, {
    method: 'DELETE'
  })
}

export async function importPlanJson(
  plan: SavedImportPlan | Record<string, unknown>,
  planName?: string
): Promise<SavedImportPlan> {
  return adminJson<SavedImportPlan>(
    '/api/import-plans/import-json',
    {
      method: 'POST',
      body: JSON.stringify({ plan, plan_name: planName })
    }
  )
}

export async function exportImportPlanFile(
  planId: string,
  format: ImportPlanExportFormat,
  planName: string
): Promise<DownloadableFile> {
  const response = await adminFetch(`/api/import-plans/${planId}/export.${format}`)
  if (!response.ok) {
    throw new Error(await responseErrorMessage(response))
  }

  return {
    blob: await response.blob(),
    filename:
      filenameFromContentDisposition(response.headers.get('Content-Disposition')) ??
      `${slugFileName(planName)}.${format}`
  }
}

async function writeImportPlan(
  url: string,
  method: 'POST' | 'PUT',
  planName: string,
  payload: ImportPlanPayload
): Promise<SavedImportPlan> {
  return adminJson<SavedImportPlan>(
    url,
    {
      method,
      body: JSON.stringify({ plan_name: planName, payload })
    }
  )
}

function filenameFromContentDisposition(value: string | null): string | null {
  if (!value) {
    return null
  }
  const encodedMatch = value.match(/filename\*=UTF-8''([^;]+)/i)
  if (encodedMatch?.[1]) {
    return sanitizeFileName(decodeURIComponent(encodedMatch[1]))
  }

  const plainMatch = value.match(/filename="?([^";]+)"?/i)
  return plainMatch?.[1] ? sanitizeFileName(plainMatch[1]) : null
}

function slugFileName(value: string): string {
  return sanitizeFileName(value.replace(/[^A-Za-z0-9._-]+/g, '_')) ?? 'import_plan'
}

function sanitizeFileName(value: string): string | null {
  const sanitized = value.replace(/[\\/:*?"<>|]+/g, '_').replace(/\s+/g, '_').trim()
  return sanitized ? sanitized : null
}
