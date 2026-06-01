import { fireEvent, render, screen } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { App } from '../src/app/App'
import { installApiMock } from './testApiMock'

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

test('does not expose forbidden Web/Admin product surfaces or flashy UI copy', async () => {
  installApiMock()
  render(<App />)

  const navLabels = [
    'Dashboard',
    'Import Library',
    'Import Plans',
    'Validation',
    'Users',
    'Devices',
    'Backups',
    'Settings',
    'Logs'
  ]

  for (const navLabel of navLabels) {
    fireEvent.click(screen.getByRole('button', { name: navLabel }))
  }

  expect(await screen.findByRole('heading', { name: 'Recent Server Events' })).toBeInTheDocument()

  const pageText = document.body.textContent ?? ''
  const forbiddenPatterns = [
    /cloud marketplace/i,
    /public sharing/i,
    /public share/i,
    /public profile/i,
    /payment/i,
    /subscription/i,
    /template system/i,
    /text-to-speech/i,
    /\btts\b/i,
    /connected to cloud/i,
    /cloud sync/i,
    /confetti/i,
    /mascot/i,
    /page dots/i,
    /neon/i
  ]

  for (const pattern of forbiddenPatterns) {
    expect(pageText).not.toMatch(pattern)
  }
})
