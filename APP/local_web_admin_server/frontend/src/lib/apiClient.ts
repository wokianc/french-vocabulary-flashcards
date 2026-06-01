import { adminFetch } from '../features/admin/adminFetch'
import { parseJsonResponse } from './http'

export async function publicJson<T>(
  url: string,
  init: RequestInit = {}
): Promise<T> {
  const requestInit = withJsonHeaders(init)
  const response = isEmptyRequestInit(requestInit)
    ? await fetch(url)
    : await fetch(url, requestInit)
  return parseJsonResponse<T>(response)
}

export async function adminJson<T>(
  url: string,
  init: RequestInit = {}
): Promise<T> {
  const requestInit = withJsonHeaders(init)
  const response = isEmptyRequestInit(requestInit)
    ? await adminFetch(url)
    : await adminFetch(url, requestInit)
  return parseJsonResponse<T>(response)
}

export async function adminForm<T>(
  url: string,
  formData: FormData,
  init: Omit<RequestInit, 'body'> = {}
): Promise<T> {
  return parseJsonResponse<T>(
    await adminFetch(url, {
      ...init,
      method: init.method ?? 'POST',
      body: formData
    })
  )
}

function withJsonHeaders(init: RequestInit): RequestInit {
  if (init.body === undefined || init.body instanceof FormData) {
    return init
  }
  const headers = headersToRecord(init.headers)
  const hasContentType = Object.keys(headers).some(
    (name) => name.toLowerCase() === 'content-type'
  )
  if (!hasContentType) {
    headers['Content-Type'] = 'application/json'
  }
  return { ...init, headers }
}

function headersToRecord(headers?: HeadersInit): Record<string, string> {
  if (headers instanceof Headers) {
    return Object.fromEntries(headers.entries())
  }
  if (Array.isArray(headers)) {
    return Object.fromEntries(headers)
  }
  return { ...(headers ?? {}) }
}

function isEmptyRequestInit(init: RequestInit): boolean {
  return Object.keys(init).length === 0
}
