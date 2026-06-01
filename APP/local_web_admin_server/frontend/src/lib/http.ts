export async function responseErrorMessage(response: Response): Promise<string> {
  try {
    const payload = (await response.json()) as { detail?: unknown }
    if (typeof payload.detail === 'string' && payload.detail) {
      return redactSensitiveText(payload.detail)
    }
    if (payload.detail) {
      return redactSensitiveText(JSON.stringify(payload.detail))
    }
  } catch {
    return `Request failed with HTTP ${response.status}`
  }
  return `Request failed with HTTP ${response.status}`
}

export async function parseJsonResponse<T>(response: Response): Promise<T> {
  if (!response.ok) {
    throw new Error(await responseErrorMessage(response))
  }
  if (response.status === 204) {
    return undefined as T
  }
  if (typeof response.text !== 'function') {
    if (typeof response.json !== 'function') {
      return undefined as T
    }
    return response.json() as Promise<T>
  }
  const text = await response.text()
  if (!text) {
    return undefined as T
  }
  return JSON.parse(text) as T
}

export function redactSensitiveText(text: string): string {
  return text
    .replace(/\bBearer\s+[A-Za-z0-9._~+/-]+=*/gi, 'Bearer [redacted]')
    .replace(
      /(["']?\b(?:session[_-]?token|csrf[_-]?token|password|passwd|pwd|authorization|secret|token)\b["']?\s*[:=]\s*)["']?[^"',}\s]+["']?/gi,
      '$1[redacted]'
    )
}
