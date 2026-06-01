import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { App } from '../src/app/App'
import { callsTo, installApiMock, jsonResponse, savedImportPlanSummary } from './testApiMock'

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

test('navigates every Web Admin workspace without losing the app shell', async () => {
  const fetchMock = installApiMock()
  const consoleError = vi.spyOn(console, 'error').mockImplementation(() => undefined)

  render(<App />)

  expect(screen.getByRole('navigation', { name: 'Admin sections' })).toBeInTheDocument()
  expect(await screen.findByRole('heading', { name: 'Server Health' })).toBeInTheDocument()
  expect(callsTo(fetchMock, '/api/health')).toHaveLength(1)
  expect(callsTo(fetchMock, '/api/server/dashboard')).toHaveLength(1)

  const sections = [
    { nav: 'Dashboard', heading: 'Server Health' },
    { nav: 'Import Library', heading: 'Sheet to Mobile Group Builder' },
    { nav: 'Import Plans', heading: 'Import Plan Library' },
    { nav: 'Validation', heading: 'Validation Report' },
    { nav: 'Users', heading: 'Account Directory' },
    { nav: 'Devices', heading: 'Device Sessions' },
    { nav: 'Backups', heading: 'Local Backup Status' },
    { nav: 'Settings', heading: 'Security Rules' },
    { nav: 'Logs', heading: 'Recent Server Events' }
  ]

  for (const section of sections) {
    const navButton = screen.getByRole('button', { name: section.nav })
    fireEvent.click(navButton)
    expect(await screen.findByRole('heading', { name: section.heading })).toBeInTheDocument()
    expect(navButton).toHaveAttribute('aria-current', 'page')
    expect(screen.getByRole('main', { name: 'Admin workspace' })).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Refresh Status' })).toBeInTheDocument()
  }

  const forbiddenCopy = [
    /cloud marketplace/i,
    /public share/i,
    /public profile/i,
    /payment/i,
    /subscription/i,
    /template system/i,
    /text-to-speech/i,
    /\btts\b/i,
    /confetti/i,
    /mascot/i,
    /page dots/i
  ]
  for (const pattern of forbiddenCopy) {
    expect(screen.queryByText(pattern)).not.toBeInTheDocument()
  }

  await waitFor(() => expect(consoleError).not.toHaveBeenCalled())
})

test('recovers the app shell when health and dashboard requests fail', async () => {
  const fetchMock = installApiMock({
    'GET /api/health': jsonResponse({ detail: 'Health endpoint offline' }, 503),
    'GET /api/server/dashboard': jsonResponse({ detail: 'Dashboard unavailable' }, 500)
  })
  const consoleError = vi.spyOn(console, 'error').mockImplementation(() => undefined)

  render(<App />)

  expect(screen.getByRole('navigation', { name: 'Admin sections' })).toBeInTheDocument()
  expect(await screen.findByText('Health check unavailable')).toBeInTheDocument()
  expect(screen.getByText('Unavailable')).toBeInTheDocument()
  expect(await screen.findByRole('alert')).toHaveTextContent('Dashboard unavailable')
  expect(screen.getByRole('button', { name: 'Retry Dashboard' })).toBeEnabled()
  expect(screen.getByRole('button', { name: 'Refresh Status' })).toBeEnabled()
  expect(callsTo(fetchMock, '/api/health')).toHaveLength(1)
  expect(callsTo(fetchMock, '/api/server/dashboard')).toHaveLength(1)

  fireEvent.click(screen.getByRole('button', { name: 'Import Library' }))

  expect(await screen.findByRole('heading', { name: 'Sheet to Mobile Group Builder' })).toBeInTheDocument()
  expect(screen.getByRole('button', { name: 'Import Library' })).toHaveAttribute(
    'aria-current',
    'page'
  )
  await waitFor(() => expect(consoleError).not.toHaveBeenCalled())
})

test('does not surface stale workspace state when a slow response arrives after navigation', async () => {
  let resolveImportPlans: (value: unknown) => void = () => undefined
  const fetchMock = installApiMock({
    'GET /api/import-plans': () =>
      new Promise((resolve) => {
        resolveImportPlans = resolve
      })
  })
  const consoleError = vi.spyOn(console, 'error').mockImplementation(() => undefined)

  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Import Plans' }))
  await waitFor(() => expect(callsTo(fetchMock, '/api/import-plans')).toHaveLength(1))
  expect(screen.getByText('Working')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Validation' }))
  expect(await screen.findByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()

  resolveImportPlans({ plans: [savedImportPlanSummary] })

  await waitFor(() => {
    expect(screen.getByRole('heading', { name: 'Validation Report' })).toBeInTheDocument()
    expect(screen.queryByText('Saved plans loaded')).not.toBeInTheDocument()
    expect(screen.queryByText('Daily Food Plan')).not.toBeInTheDocument()
    expect(consoleError).not.toHaveBeenCalled()
  })
})
