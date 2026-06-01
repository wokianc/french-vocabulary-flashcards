import { responseErrorMessage } from '../../lib/http'

const UNSAFE_METHODS = new Set(['POST', 'PUT', 'PATCH', 'DELETE'])

type AdminSession = {
  session_token: string
  csrf_token: string
}

let adminSessionPromise: Promise<AdminSession> | null = null

export async function adminFetch(input: RequestInfo | URL, init: RequestInit = {}) {
  const method = (init.method ?? 'GET').toUpperCase()
  if (!UNSAFE_METHODS.has(method)) {
    return fetch(input, init)
  }

  const session = await getAdminSession()
  const headers = headersToRecord(init.headers)
  headers['X-Admin-CSRF'] = session.csrf_token
  headers['X-Admin-Session'] = session.session_token
  return fetch(input, { ...init, headers })
}

export function resetAdminSessionForTests() {
  adminSessionPromise = null
}

async function getAdminSession(): Promise<AdminSession> {
  if (!adminSessionPromise) {
    adminSessionPromise = fetch('/api/admin/session')
      .then(async (response) => {
        if (!response.ok) {
          throw new Error(await responseErrorMessage(response))
        }
        return response.json() as Promise<AdminSession>
      })
      .catch((error) => {
        adminSessionPromise = null
        throw error
      })
  }
  return adminSessionPromise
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
