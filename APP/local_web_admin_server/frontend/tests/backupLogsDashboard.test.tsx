import { fireEvent, render, screen, within } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { App } from '../src/app/App'
import {
  backupStatusResponse,
  healthResponse,
  installApiMock,
  jsonResponse,
  logsResponse
} from './testApiMock'

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

test('renders dashboard health, library, user, device, build, sync, and validation summaries', async () => {
  installApiMock()
  render(<App />)

  expect(await screen.findByLabelText('Server dashboard')).toBeInTheDocument()
  expect(screen.getByText('4')).toBeInTheDocument()
  expect(screen.getByText('120')).toBeInTheDocument()
  expect(screen.getByText('80')).toBeInTheDocument()
  expect(screen.getByText('1 / 3')).toBeInTheDocument()
  expect(screen.getAllByText('20260512T101500Z_ab12cd34').length).toBeGreaterThan(0)
  expect(screen.getByText('missing_required_column')).toBeInTheDocument()
  expect(screen.getByText('Animals.xlsx / Nouns / Row 1')).toBeInTheDocument()
  expect(screen.getByText('50 files / 200.0 MB each')).toBeInTheDocument()
})

test('renders logs, empty log state, and readable log errors without sensitive values', async () => {
  installApiMock({
    'GET /api/server/logs': {
      ...logsResponse,
      entries: [
        ...logsResponse.entries,
        {
          timestamp: '2026-05-12T10:26:00+0000',
          level: 'WARNING',
          source: 'backend.app.sync',
          message:
            'POST /api/mobile/sync Authorization: Bearer raw-session-secret-value password=plain-credential-value token=raw-token-value'
        }
      ]
    }
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Logs' }))

  expect(await screen.findByLabelText('Server logs')).toBeInTheDocument()
  expect(screen.getByText('GET /api/health 200 3.2ms')).toBeInTheDocument()
  expect(screen.getByText('Validation report failed to save')).toBeInTheDocument()
  expect(screen.getByText(/POST \/api\/mobile\/sync/)).toBeInTheDocument()
  expect(screen.getAllByText(/\[redacted\]/i).length).toBeGreaterThan(0)
  expect(screen.getByText('install_env_20260512_101010_abcd1234.log')).toBeInTheDocument()
  expect(document.body.textContent).not.toContain('raw-session-secret-value')
  expect(document.body.textContent).not.toContain('plain-credential-value')
  expect(document.body.textContent).not.toContain('raw-token-value')

  vi.unstubAllGlobals()
  installApiMock({
    'GET /api/server/logs': {
      ...logsResponse,
      entries: [],
      installer_logs: []
    }
  })
  render(<App />)
  const emptyLogButtons = screen.getAllByRole('button', { name: 'Logs' })
  fireEvent.click(emptyLogButtons[emptyLogButtons.length - 1])
  expect(await screen.findByText('No runtime log entries yet')).toBeInTheDocument()
  expect(screen.getByText('No installer logs')).toBeInTheDocument()

  vi.unstubAllGlobals()
  installApiMock({
    'GET /api/server/logs': jsonResponse({ detail: 'Logs unavailable' }, 500)
  })
  render(<App />)
  const errorLogButtons = screen.getAllByRole('button', { name: 'Logs' })
  fireEvent.click(errorLogButtons[errorLogButtons.length - 1])
  expect(await screen.findByRole('alert')).toHaveTextContent('Logs unavailable')
})

test('blocks oversized backup restores before posting form data', async () => {
  const fetchMock = installApiMock({
    'GET /api/health': {
      ...healthResponse,
      runtime_limits: {
        ...healthResponse.runtime_limits,
        max_backup_restore_bytes: 4
      }
    }
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Backups' }))
  expect(await screen.findByRole('heading', { level: 1, name: 'Backup and Restore' })).toBeInTheDocument()

  const backupFileInput = screen.getByLabelText('Backup ZIP file') as HTMLInputElement
  Object.defineProperty(backupFileInput, 'files', {
    configurable: true,
    value: [new File([new Uint8Array(8)], 'too-large.zip', { type: 'application/zip' })]
  })
  fireEvent.change(backupFileInput)

  expect(await screen.findByRole('alert')).toHaveTextContent(
    'maximum backup restore size is 4 B'
  )
  expect(fetchMock).not.toHaveBeenCalledWith(
    '/api/backups/restore',
    expect.anything()
  )
})

test('creates backups, exposes download links, and guards restore with exact confirmation', async () => {
  const fetchMock = installApiMock()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Backups' }))

  expect(await screen.findByRole('heading', { level: 1, name: 'Backup and Restore' })).toBeInTheDocument()
  const backupWorkspace = screen.getByLabelText('Backup and restore')
  expect(within(backupWorkspace).getByText(backupStatusResponse.data_dir)).toBeInTheDocument()
  expect(screen.getByText('french_vocab_backup_20260512_032200_abcd.zip')).toBeInTheDocument()
  expect(screen.getByRole('link', { name: 'Download backup' })).toHaveAttribute(
    'href',
    '/api/backups/french_vocab_backup_20260512_032200_abcd.zip'
  )

  fireEvent.click(screen.getByRole('button', { name: 'Create Backup' }))
  expect(await screen.findByText('Backup created.')).toBeInTheDocument()

  const restoreButton = screen.getByRole('button', { name: 'Restore Backup' })
  expect(restoreButton).toBeDisabled()
  expect(fetchMock).not.toHaveBeenCalledWith(
    '/api/backups/restore',
    expect.anything()
  )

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
  expect(restoreButton).toBeDisabled()
  expect(fetchMock).not.toHaveBeenCalledWith(
    '/api/backups/restore',
    expect.anything()
  )

  fireEvent.change(screen.getByLabelText('Restore confirmation'), {
    target: { value: 'RESTORE LOCAL DATA' }
  })
  fireEvent.click(restoreButton)

  expect(await screen.findByText('Backup restored.')).toBeInTheDocument()
  expect(fetchMock).toHaveBeenCalledWith(
    '/api/backups/restore',
    expect.objectContaining({
      body: expect.any(FormData),
      method: 'POST'
    })
  )
})
