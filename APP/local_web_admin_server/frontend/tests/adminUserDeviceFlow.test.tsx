import { fireEvent, render, screen, waitFor } from '@testing-library/react'
import { afterEach, expect, test, vi } from 'vitest'

import { App } from '../src/app/App'
import {
  adminDevicesResponse,
  adminUsersResponse,
  installApiMock,
  jsonResponse
} from './testApiMock'

afterEach(() => {
  vi.unstubAllGlobals()
  vi.restoreAllMocks()
})

test('covers user loading, success, creation, registration, and password reset states', async () => {
  const fetchMock = installApiMock()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))

  expect(screen.getByText('Loading account data')).toBeInTheDocument()
  expect(await screen.findByRole('heading', { name: 'Account Directory' })).toBeInTheDocument()
  expect(screen.getByText('Active devices: 1 / 3')).toBeInTheDocument()

  const usernameInput = screen.getByLabelText('Username')
  const passwordInput = screen.getByLabelText('Initial password')
  expect(usernameInput).toHaveAttribute('required')
  expect(usernameInput).toHaveAttribute('pattern', '[A-Za-z0-9_.\\-]+')
  expect(passwordInput).toHaveAttribute('type', 'password')
  expect(passwordInput).toHaveAttribute('minLength', '8')

  fireEvent.change(usernameInput, { target: { value: 'luc' } })
  fireEvent.change(screen.getByLabelText('Display name'), { target: { value: 'Luc Martin' } })
  fireEvent.change(passwordInput, { target: { value: 'NouvellePass9!' } })
  fireEvent.click(screen.getByRole('button', { name: 'Create User' }))

  expect(await screen.findByText('User created.')).toBeInTheDocument()
  expect(screen.queryByText('NouvellePass9!')).not.toBeInTheDocument()
  expect(fetchMock).toHaveBeenCalledWith(
    '/api/admin/users',
    expect.objectContaining({
      body: JSON.stringify({
        username: 'luc',
        display_name: 'Luc Martin',
        password: 'NouvellePass9!'
      }),
      method: 'POST'
    })
  )

  fireEvent.click(screen.getByRole('switch', { name: 'Allow mobile registration' }))
  expect(await screen.findByText('Mobile registration disabled.')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Reset Password for marie' }))
  fireEvent.change(screen.getByLabelText('New password for marie'), {
    target: { value: 'NouveauPass9!' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Confirm Password Reset' }))

  expect(await screen.findByText('Password reset.')).toBeInTheDocument()
  expect(screen.queryByText('NouveauPass9!')).not.toBeInTheDocument()
})

test('redacts password and session-looking values from user administration errors', async () => {
  installApiMock({
    'POST /api/admin/users': jsonResponse(
      {
        detail:
          'create failed: password=NouvellePass9! session_token=admin-session-test csrf_token=admin-csrf-test'
      },
      400
    )
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))

  await screen.findByRole('heading', { name: 'Account Directory' })
  fireEvent.change(screen.getByLabelText('Username'), { target: { value: 'luc' } })
  fireEvent.change(screen.getByLabelText('Display name'), { target: { value: 'Luc Martin' } })
  fireEvent.change(screen.getByLabelText('Initial password'), {
    target: { value: 'NouvellePass9!' }
  })
  fireEvent.click(screen.getByRole('button', { name: 'Create User' }))

  const alert = await screen.findByRole('alert')
  expect(alert).toHaveTextContent(/redacted/i)
  expect(document.body.textContent).not.toContain('NouvellePass9!')
  expect(document.body.textContent).not.toContain('admin-session-test')
  expect(document.body.textContent).not.toContain('admin-csrf-test')
})

test('moves focus into and back out of the password reset panel', async () => {
  installApiMock()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))

  await screen.findByRole('heading', { name: 'Account Directory' })
  const resetButton = screen.getByRole('button', { name: 'Reset Password for marie' })
  resetButton.focus()
  fireEvent.click(resetButton)

  await waitFor(() =>
    expect(screen.getByLabelText('New password for marie')).toHaveFocus()
  )

  fireEvent.click(screen.getByRole('button', { name: 'Cancel' }))

  await waitFor(() => expect(resetButton).toHaveFocus())
})

test('shows empty and error states for user and device administration', async () => {
  installApiMock({
    'GET /api/admin/users': {
      ...adminUsersResponse,
      users: []
    },
    'GET /api/admin/devices': {
      ...adminDevicesResponse,
      devices: []
    }
  })
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Users' }))
  expect(await screen.findByText('No local users')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Devices' }))
  expect(await screen.findByText('No known devices')).toBeInTheDocument()

  vi.unstubAllGlobals()
  installApiMock({
    'GET /api/admin/users': jsonResponse({ detail: 'Admin users unavailable' }, 500)
  })
  render(<App />)

  const userButtons = screen.getAllByRole('button', { name: 'Users' })
  fireEvent.click(userButtons[userButtons.length - 1])
  expect(await screen.findByRole('alert')).toHaveTextContent('Admin users unavailable')
})

test('force logout updates the device and user summaries without exposing session secrets', async () => {
  const fetchMock = installApiMock()
  render(<App />)

  fireEvent.click(screen.getByRole('button', { name: 'Devices' }))

  expect(await screen.findByRole('heading', { name: 'Device Sessions' })).toBeInTheDocument()
  expect(screen.getByText("Marie's iPhone")).toBeInTheDocument()
  expect(screen.getByText('ipho...e-13')).toBeInTheDocument()
  expect(screen.queryByText(/session token/i)).not.toBeInTheDocument()
  expect(screen.queryByText(/secret/i)).not.toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: "Force Logout Marie's iPhone" }))

  expect(await screen.findByText('Device logged out.')).toBeInTheDocument()
  expect(screen.getByText('logged_out')).toBeInTheDocument()
  expect(fetchMock).toHaveBeenCalledWith(
    '/api/admin/devices/device-record-1/force-logout',
    expect.objectContaining({ method: 'POST' })
  )
})
