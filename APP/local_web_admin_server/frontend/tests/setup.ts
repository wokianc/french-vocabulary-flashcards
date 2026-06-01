import '@testing-library/jest-dom/vitest'
import { afterEach } from 'vitest'

import { resetAdminSessionForTests } from '../src/features/admin/adminFetch'

afterEach(() => {
  resetAdminSessionForTests()
})
