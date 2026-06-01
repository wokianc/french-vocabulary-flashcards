import { afterEach, expect, test, vi } from 'vitest'

import { adminFetch, resetAdminSessionForTests } from '../src/features/admin/adminFetch'

afterEach(() => {
  resetAdminSessionForTests()
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

test('unsafe admin requests fail closed when admin session bootstrap fails', async () => {
  const fetchMock = vi.fn(async (input: RequestInfo | URL) => {
    if (String(input) === '/api/admin/session') {
      return new Response(JSON.stringify({ detail: 'Admin session unavailable' }), {
        status: 500,
        headers: { 'Content-Type': 'application/json' }
      })
    }
    return new Response('{}', { status: 200 })
  })
  vi.stubGlobal('fetch', fetchMock)

  await expect(
    adminFetch('/api/admin/users', { method: 'POST', body: '{}' })
  ).rejects.toThrow('Admin session unavailable')

  expect(fetchMock).toHaveBeenCalledTimes(1)
  expect(fetchMock).toHaveBeenCalledWith('/api/admin/session')
})
