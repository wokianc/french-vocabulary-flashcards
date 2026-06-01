import { type FormEvent, useCallback, useEffect, useMemo, useRef, useState } from 'react'

import { adminJson } from '../../lib/apiClient'

type ManagementView = 'users' | 'devices'

type SyncSummary = {
  last_sync_at: string | null
  successful_sync_count: number
  failed_sync_count: number
}

type AdminUser = {
  id: string
  username: string
  display_name: string
  is_active: boolean
  created_at: string
  updated_at: string
  active_device_count: number
  total_device_count: number
  sync_summary: SyncSummary
}

type AdminUsersResponse = {
  allow_mobile_registration: boolean
  active_device_limit: number
  users: AdminUser[]
}

type DeviceStatus = 'active' | 'inactive' | 'logged_out'

type AdminDevice = {
  id: string
  user_id: string
  username: string
  display_name: string
  device_name: string
  platform: string
  device_id_short: string
  last_seen_at: string
  session_expires_at: string | null
  status: DeviceStatus
}

type AdminDevicesResponse = {
  active_device_limit: number
  devices: AdminDevice[]
}

type CreateUserForm = {
  username: string
  display_name: string
  password: string
}

type ResetPasswordState = {
  userId: string
  username: string
  password: string
} | null

const emptyCreateUserForm: CreateUserForm = {
  username: '',
  display_name: '',
  password: ''
}

export function UserDeviceManagement({ view }: { view: ManagementView }) {
  const [usersData, setUsersData] = useState<AdminUsersResponse | null>(null)
  const [devicesData, setDevicesData] = useState<AdminDevicesResponse | null>(null)
  const [loading, setLoading] = useState(true)
  const [busyAction, setBusyAction] = useState<string | null>(null)
  const [error, setError] = useState<string | null>(null)
  const [notice, setNotice] = useState<string | null>(null)
  const [createUserForm, setCreateUserForm] = useState<CreateUserForm>(emptyCreateUserForm)
  const [displayNameEdits, setDisplayNameEdits] = useState<Record<string, string>>({})
  const [resetPassword, setResetPassword] = useState<ResetPasswordState>(null)

  const loadAdminData = useCallback(async () => {
    setLoading(true)
    setError(null)

    try {
      const [users, devices] = await Promise.all([
        apiRequest<AdminUsersResponse>('/api/admin/users'),
        apiRequest<AdminDevicesResponse>('/api/admin/devices')
      ])
      setUsersData(users)
      setDevicesData(devices)
      setDisplayNameEdits(
        Object.fromEntries(users.users.map((user) => [user.id, user.display_name]))
      )
    } catch (loadError) {
      setError(toErrorMessage(loadError))
    } finally {
      setLoading(false)
    }
  }, [])

  useEffect(() => {
    void loadAdminData()
  }, [loadAdminData])

  const summary = useMemo(() => {
    const users = usersData?.users ?? []
    const devices = devicesData?.devices ?? []
    return {
      activeUsers: users.filter((user) => user.is_active).length,
      totalUsers: users.length,
      activeDevices: devices.filter((device) => device.status === 'active').length,
      totalDevices: devices.length,
      deviceLimit: usersData?.active_device_limit ?? devicesData?.active_device_limit ?? 3,
      registration: usersData?.allow_mobile_registration ? 'Enabled' : 'Disabled'
    }
  }, [devicesData, usersData])

  const showNotice = useCallback((message: string) => {
    setNotice(message)
    setError(null)
  }, [])

  const createUser = useCallback(
    async (event: FormEvent<HTMLFormElement>) => {
      event.preventDefault()
      setBusyAction('create-user')
      setNotice(null)
      setError(null)

      try {
        const created = await apiRequest<AdminUser>('/api/admin/users', {
          body: JSON.stringify(createUserForm),
          method: 'POST'
        })
        setUsersData((current) =>
          current
            ? {
                ...current,
                users: [created, ...current.users]
              }
            : current
        )
        setDisplayNameEdits((current) => ({
          ...current,
          [created.id]: created.display_name
        }))
        setCreateUserForm(emptyCreateUserForm)
        showNotice('User created.')
      } catch (createError) {
        setError(toErrorMessage(createError))
      } finally {
        setBusyAction(null)
      }
    },
    [createUserForm, showNotice]
  )

  const toggleRegistration = useCallback(async () => {
    if (!usersData) {
      return
    }

    const nextValue = !usersData.allow_mobile_registration
    setBusyAction('registration')
    setNotice(null)
    setError(null)

    try {
      const updated = await apiRequest<{ allow_mobile_registration: boolean }>(
        '/api/admin/settings/mobile-registration',
        {
          body: JSON.stringify({ allow_mobile_registration: nextValue }),
          method: 'PUT'
        }
      )
      setUsersData((current) =>
        current
          ? {
              ...current,
              allow_mobile_registration: updated.allow_mobile_registration
            }
          : current
      )
      showNotice(
        updated.allow_mobile_registration
          ? 'Mobile registration enabled.'
          : 'Mobile registration disabled.'
      )
    } catch (toggleError) {
      setError(toErrorMessage(toggleError))
    } finally {
      setBusyAction(null)
    }
  }, [showNotice, usersData])

  const saveDisplayName = useCallback(
    async (user: AdminUser) => {
      const nextDisplayName = displayNameEdits[user.id]?.trim()
      if (!nextDisplayName || nextDisplayName === user.display_name) {
        return
      }

      setBusyAction(`save-${user.id}`)
      setNotice(null)
      setError(null)

      try {
        const updated = await apiRequest<AdminUser>(`/api/admin/users/${user.id}`, {
          body: JSON.stringify({ display_name: nextDisplayName }),
          method: 'PATCH'
        })
        setUsersData((current) =>
          current
            ? {
                ...current,
                users: current.users.map((item) => (item.id === updated.id ? updated : item))
              }
            : current
        )
        setDisplayNameEdits((current) => ({
          ...current,
          [updated.id]: updated.display_name
        }))
        showNotice('Display name updated.')
      } catch (saveError) {
        setError(toErrorMessage(saveError))
      } finally {
        setBusyAction(null)
      }
    },
    [displayNameEdits, showNotice]
  )

  const setUserActive = useCallback(
    async (user: AdminUser, isActive: boolean) => {
      setBusyAction(`active-${user.id}`)
      setNotice(null)
      setError(null)

      try {
        const updated = await apiRequest<AdminUser>(`/api/admin/users/${user.id}`, {
          body: JSON.stringify({ is_active: isActive }),
          method: 'PATCH'
        })
        setUsersData((current) =>
          current
            ? {
                ...current,
                users: current.users.map((item) => (item.id === updated.id ? updated : item))
              }
            : current
        )
        if (!isActive) {
          setDevicesData((current) =>
            current
              ? {
                  ...current,
                  devices: current.devices.map((device) =>
                    device.user_id === user.id ? { ...device, status: 'logged_out' } : device
                  )
                }
              : current
          )
        }
        showNotice(isActive ? 'User activated.' : 'User deactivated.')
      } catch (activeError) {
        setError(toErrorMessage(activeError))
      } finally {
        setBusyAction(null)
      }
    },
    [showNotice]
  )

  const confirmPasswordReset = useCallback(
    async (event: FormEvent<HTMLFormElement>) => {
      event.preventDefault()
      if (!resetPassword) {
        return
      }

      setBusyAction(`reset-${resetPassword.userId}`)
      setNotice(null)
      setError(null)

      try {
        await apiRequest<{ status: string }>(
          `/api/admin/users/${resetPassword.userId}/reset-password`,
          {
            body: JSON.stringify({ password: resetPassword.password }),
            method: 'POST'
          }
        )
        setResetPassword(null)
        setDevicesData((current) =>
          current
            ? {
                ...current,
                devices: current.devices.map((device) =>
                  device.user_id === resetPassword.userId
                    ? { ...device, status: 'logged_out' }
                    : device
                )
              }
            : current
        )
        showNotice('Password reset.')
      } catch (resetError) {
        setError(toErrorMessage(resetError))
      } finally {
        setBusyAction(null)
      }
    },
    [resetPassword, showNotice]
  )

  const forceLogoutDevice = useCallback(
    async (device: AdminDevice) => {
      setBusyAction(`logout-${device.id}`)
      setNotice(null)
      setError(null)

      try {
        await apiRequest<{ status: string }>(`/api/admin/devices/${device.id}/force-logout`, {
          method: 'POST'
        })
        setDevicesData((current) =>
          current
            ? {
                ...current,
                devices: current.devices.map((item) =>
                  item.id === device.id ? { ...item, status: 'logged_out' } : item
                )
              }
            : current
        )
        setUsersData((current) =>
          current
            ? {
                ...current,
                users: current.users.map((user) =>
                  user.id === device.user_id
                    ? {
                        ...user,
                        active_device_count: Math.max(0, user.active_device_count - 1)
                      }
                    : user
                )
              }
            : current
        )
        showNotice('Device logged out.')
      } catch (logoutError) {
        setError(toErrorMessage(logoutError))
      } finally {
        setBusyAction(null)
      }
    },
    [showNotice]
  )

  return (
    <section className="management-workspace" aria-label="User and device management">
      <div className="management-summary" aria-label="Account and device summary">
        <SummaryTile label="Users" value={`${summary.activeUsers} / ${summary.totalUsers}`} />
        <SummaryTile
          label="Active devices"
          value={`${summary.activeDevices} / ${summary.deviceLimit}`}
        />
        <SummaryTile label="Known devices" value={String(summary.totalDevices)} />
        <SummaryTile label="Registration" value={summary.registration} />
      </div>

      {error ? (
        <div className="status-message status-message-error" role="alert">
          {error}
        </div>
      ) : null}
      {notice ? (
        <div className="status-message" role="status">
          {notice}
        </div>
      ) : null}

      {loading ? (
        <div className="empty-state" role="status">
          Loading account data
        </div>
      ) : view === 'users' ? (
        <UsersWorkspace
          busyAction={busyAction}
          createUser={createUser}
          createUserForm={createUserForm}
          displayNameEdits={displayNameEdits}
          onCreateUserChange={setCreateUserForm}
          onDisplayNameChange={setDisplayNameEdits}
          onRegistrationToggle={toggleRegistration}
          onResetPasswordChange={setResetPassword}
          onSaveDisplayName={saveDisplayName}
          onSetUserActive={setUserActive}
          onSubmitPasswordReset={confirmPasswordReset}
          passwordResetState={resetPassword}
          usersData={usersData}
        />
      ) : (
        <DevicesWorkspace
          busyAction={busyAction}
          devicesData={devicesData}
          onForceLogout={forceLogoutDevice}
        />
      )}
    </section>
  )
}

function SummaryTile({ label, value }: { label: string; value: string }) {
  return (
    <article className="metric-card management-metric">
      <span>{label}</span>
      <strong>{value}</strong>
    </article>
  )
}

function UsersWorkspace({
  busyAction,
  createUser,
  createUserForm,
  displayNameEdits,
  onCreateUserChange,
  onDisplayNameChange,
  onRegistrationToggle,
  onResetPasswordChange,
  onSaveDisplayName,
  onSetUserActive,
  onSubmitPasswordReset,
  passwordResetState,
  usersData
}: {
  busyAction: string | null
  createUser: (event: FormEvent<HTMLFormElement>) => void
  createUserForm: CreateUserForm
  displayNameEdits: Record<string, string>
  onCreateUserChange: (form: CreateUserForm) => void
  onDisplayNameChange: (edits: Record<string, string>) => void
  onRegistrationToggle: () => void
  onResetPasswordChange: (state: ResetPasswordState) => void
  onSaveDisplayName: (user: AdminUser) => void
  onSetUserActive: (user: AdminUser, isActive: boolean) => void
  onSubmitPasswordReset: (event: FormEvent<HTMLFormElement>) => void
  passwordResetState: ResetPasswordState
  usersData: AdminUsersResponse | null
}) {
  const users = usersData?.users ?? []
  const passwordReset = passwordResetState
  const resetTriggerRefs = useRef<Record<string, HTMLButtonElement | null>>({})
  const cancelPasswordReset = () => {
    const trigger = passwordReset ? resetTriggerRefs.current[passwordReset.userId] : null
    onResetPasswordChange(null)
    trigger?.focus()
  }

  return (
    <div className="management-grid">
      <section className="panel panel-large">
        <div className="panel-header">
          <div>
            <p className="eyebrow">Accounts</p>
            <h3>Account Directory</h3>
          </div>
          <button
            aria-checked={usersData?.allow_mobile_registration ?? false}
            aria-label="Allow mobile registration"
            className="switch-control"
            disabled={busyAction === 'registration'}
            onClick={onRegistrationToggle}
            role="switch"
            type="button"
          >
            <span>{usersData?.allow_mobile_registration ? 'On' : 'Off'}</span>
          </button>
        </div>

        {users.length ? (
          <div className="table-wrap">
            <table className="management-table">
              <caption className="sr-only">Local user accounts</caption>
              <thead>
                <tr>
                  <th scope="col">User</th>
                  <th scope="col">Display name</th>
                  <th scope="col">Devices</th>
                  <th scope="col">Sync</th>
                  <th scope="col">Status</th>
                  <th scope="col">Actions</th>
                </tr>
              </thead>
              <tbody>
                {users.map((user) => (
                  <tr key={user.id}>
                    <th scope="row">
                      <span className="stacked-cell">
                        <strong>{user.username}</strong>
                        <small>Created {formatDate(user.created_at)}</small>
                      </span>
                    </th>
                    <td>
                      <label className="inline-edit">
                        <span className="sr-only">Display name for {user.username}</span>
                        <input
                          aria-label={`Display name for ${user.username}`}
                          maxLength={100}
                          onChange={(event) =>
                            onDisplayNameChange({
                              ...displayNameEdits,
                              [user.id]: event.currentTarget.value
                            })
                          }
                          value={displayNameEdits[user.id] ?? user.display_name}
                        />
                      </label>
                    </td>
                    <td>
                      Active devices: {user.active_device_count} /{' '}
                      {usersData?.active_device_limit ?? 3}
                    </td>
                    <td>
                      <span className="stacked-cell">
                        <strong>{formatDate(user.sync_summary.last_sync_at)}</strong>
                        <small>
                          {user.sync_summary.successful_sync_count} ok /{' '}
                          {user.sync_summary.failed_sync_count} failed
                        </small>
                      </span>
                    </td>
                    <td>
                      <span
                        className={
                          user.is_active
                            ? 'status-chip status-chip-success'
                            : 'status-chip status-chip-error'
                        }
                      >
                        {user.is_active ? 'Active' : 'Inactive'}
                      </span>
                    </td>
                    <td>
                      <div className="row-actions">
                        <button
                          className="secondary-action compact-action"
                          disabled={busyAction === `save-${user.id}`}
                          onClick={() => onSaveDisplayName(user)}
                          type="button"
                        >
                          Save
                        </button>
                        <button
                          aria-label={`Reset Password for ${user.username}`}
                          className="secondary-action compact-action"
                          onClick={() =>
                            onResetPasswordChange({
                              userId: user.id,
                              username: user.username,
                              password: ''
                            })
                          }
                          ref={(element) => {
                            resetTriggerRefs.current[user.id] = element
                          }}
                          type="button"
                        >
                          Reset Password
                        </button>
                        <button
                          className="secondary-action compact-action"
                          disabled={busyAction === `active-${user.id}`}
                          onClick={() => onSetUserActive(user, !user.is_active)}
                          type="button"
                        >
                          {user.is_active ? 'Deactivate' : 'Activate'}
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        ) : (
          <div className="empty-state">No local users</div>
        )}
      </section>

      <aside className="panel management-side-panel">
        <div className="panel-header">
          <div>
            <p className="eyebrow">Create</p>
            <h3>Create User</h3>
          </div>
        </div>
        <form className="stacked-form" onSubmit={createUser}>
          <label>
            <span>Username</span>
            <input
              autoComplete="off"
              maxLength={64}
              onChange={(event) =>
                onCreateUserChange({
                  ...createUserForm,
                  username: event.currentTarget.value
                })
              }
              pattern={'[A-Za-z0-9_.\\-]+'}
              required
              value={createUserForm.username}
            />
          </label>
          <label>
            <span>Display name</span>
            <input
              autoComplete="off"
              maxLength={100}
              onChange={(event) =>
                onCreateUserChange({
                  ...createUserForm,
                  display_name: event.currentTarget.value
                })
              }
              required
              value={createUserForm.display_name}
            />
          </label>
          <label>
            <span>Initial password</span>
            <input
              autoComplete="new-password"
              minLength={8}
              onChange={(event) =>
                onCreateUserChange({
                  ...createUserForm,
                  password: event.currentTarget.value
                })
              }
              required
              type="password"
              value={createUserForm.password}
            />
          </label>
          <button
            className="primary-action"
            disabled={busyAction === 'create-user'}
            type="submit"
          >
            Create User
          </button>
        </form>

        {passwordReset ? (
          <form className="stacked-form reset-form" onSubmit={onSubmitPasswordReset}>
            <div>
              <p className="eyebrow">Password</p>
              <h3>Reset Password</h3>
            </div>
            <label>
              <span>New password</span>
              <input
                aria-label={`New password for ${passwordReset.username}`}
                autoComplete="new-password"
                autoFocus
                minLength={8}
                onChange={(event) =>
                  onResetPasswordChange({
                    ...passwordReset,
                    password: event.currentTarget.value
                  })
                }
                required
                type="password"
                value={passwordReset.password}
              />
            </label>
            <div className="row-actions">
              <button
                className="primary-action"
                disabled={busyAction === `reset-${passwordReset.userId}`}
                type="submit"
              >
                Confirm Password Reset
              </button>
              <button
                className="secondary-action compact-action"
                onClick={cancelPasswordReset}
                type="button"
              >
                Cancel
              </button>
            </div>
          </form>
        ) : null}
      </aside>
    </div>
  )
}

function DevicesWorkspace({
  busyAction,
  devicesData,
  onForceLogout
}: {
  busyAction: string | null
  devicesData: AdminDevicesResponse | null
  onForceLogout: (device: AdminDevice) => void
}) {
  const devices = devicesData?.devices ?? []

  return (
    <section className="panel panel-large">
      <div className="panel-header">
        <div>
          <p className="eyebrow">Mobile sessions</p>
          <h3>Device Sessions</h3>
        </div>
        <span className="status-chip status-chip-warning">
          Active devices limit: {devicesData?.active_device_limit ?? 3} per account
        </span>
      </div>

      {devices.length ? (
        <div className="table-wrap">
          <table className="management-table">
            <caption className="sr-only">Mobile device sessions</caption>
            <thead>
              <tr>
                <th scope="col">User</th>
                <th scope="col">Device</th>
                <th scope="col">Fingerprint</th>
                <th scope="col">Last seen</th>
                <th scope="col">Session expires</th>
                <th scope="col">Status</th>
                <th scope="col">Actions</th>
              </tr>
            </thead>
            <tbody>
              {devices.map((device) => (
                <tr key={device.id}>
                  <th scope="row">
                    <span className="stacked-cell">
                      <strong>{device.display_name}</strong>
                      <small>{device.username}</small>
                    </span>
                  </th>
                  <td>
                    <span className="stacked-cell">
                      <strong>{device.device_name}</strong>
                      <small>{device.platform}</small>
                    </span>
                  </td>
                  <td>{device.device_id_short}</td>
                  <td>{formatDate(device.last_seen_at)}</td>
                  <td>{formatDate(device.session_expires_at)}</td>
                  <td>
                    <span className={statusClassName(device.status)}>{device.status}</span>
                  </td>
                  <td>
                    <button
                      aria-label={`Force Logout ${device.device_name}`}
                      className="secondary-action compact-action"
                      disabled={
                        device.status !== 'active' || busyAction === `logout-${device.id}`
                      }
                      onClick={() => onForceLogout(device)}
                      type="button"
                    >
                      Force Logout
                    </button>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <div className="empty-state">No known devices</div>
      )}
    </section>
  )
}

function statusClassName(status: DeviceStatus) {
  if (status === 'active') {
    return 'status-chip status-chip-success'
  }
  if (status === 'logged_out') {
    return 'status-chip status-chip-error'
  }
  return 'status-chip status-chip-warning'
}

async function apiRequest<T>(url: string, init?: RequestInit): Promise<T> {
  return adminJson<T>(url, init)
}

function toErrorMessage(error: unknown) {
  return error instanceof Error ? error.message : 'Request failed.'
}

function formatDate(value: string | null) {
  if (!value) {
    return 'Never'
  }

  const parsed = new Date(value)
  if (Number.isNaN(parsed.getTime())) {
    return value
  }

  return parsed.toLocaleString([], {
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    month: 'short'
  })
}
