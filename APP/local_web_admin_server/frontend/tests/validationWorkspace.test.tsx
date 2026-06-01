import { fireEvent, render, screen } from '@testing-library/react'
import { expect, test } from 'vitest'

import { ValidationWorkspace } from '../src/features/validation/ValidationWorkspace'
import { installApiMock } from './testApiMock'

test('filters validation issues by severity, file, sheet, and card key, then clears filters', async () => {
  installApiMock()

  render(<ValidationWorkspace />)

  expect(await screen.findByText('4 shown')).toBeInTheDocument()
  expect(screen.getAllByText('duplicate_card_key_global')).toHaveLength(2)
  expect(screen.getByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.getByText('unreferenced_media_info')).toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Severity'), {
    target: { value: 'error' }
  })

  expect(screen.getByText('2 shown')).toBeInTheDocument()
  expect(screen.getAllByText('duplicate_card_key_global')).toHaveLength(2)
  expect(screen.queryByText('missing_audio_warning')).not.toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Excel file'), {
    target: { value: 'Animals_B.xlsx' }
  })

  expect(screen.getByText('1 shown')).toBeInTheDocument()
  expect(screen.getAllByText('Animals_B.xlsx / Common / Row 8')).toHaveLength(2)
  expect(screen.queryByText('Animals_A.xlsx / Pets / Row 2')).not.toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('Sheet'), {
    target: { value: 'Common' }
  })

  expect(screen.getByText('1 shown')).toBeInTheDocument()

  fireEvent.change(screen.getByLabelText('card_key'), {
    target: { value: 'chien_fr' }
  })

  expect(screen.getByText('0 shown')).toBeInTheDocument()
  expect(screen.getByText('No validation issues match these filters')).toBeInTheDocument()
  expect(screen.getByText('No duplicate card_key issues')).toBeInTheDocument()

  fireEvent.click(screen.getByRole('button', { name: 'Clear filters' }))

  expect(screen.getByText('4 shown')).toBeInTheDocument()
  expect(screen.getByLabelText('Severity')).toHaveValue('all')
  expect(screen.getByLabelText('Excel file')).toHaveValue('all')
  expect(screen.getByLabelText('Sheet')).toHaveValue('all')
  expect(screen.getByLabelText('card_key')).toHaveValue('')
  expect(screen.getByText('missing_audio_warning')).toBeInTheDocument()
  expect(screen.getByText('unreferenced_media_info')).toBeInTheDocument()
})
