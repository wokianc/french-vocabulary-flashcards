import { expect, test } from 'vitest'

import {
  createInitialImportPlanState,
  findDuplicateCardKeyIssues,
  groupCardCount,
  importPlanPayloadFromState,
  importPlanReducer,
  sheetUsageNames,
  type SourceSheet
} from '../src/features/import-plans/importPlanModel'

const sourceSheets: SourceSheet[] = [
  {
    id: 'sheet-animals',
    excelFile: 'nouns-a.xlsx',
    storedPath: 'uploads/excel/batch-1/nouns-a.xlsx',
    sheetName: 'Animals',
    rowCount: 2,
    mediaReferenceCount: 1,
    validationStatus: 'parsed',
    cardKeyReferences: [
      { cardKey: 'chat_fr', sourceRowNumber: 2 },
      { cardKey: 'chien_fr', sourceRowNumber: 3 }
    ]
  },
  {
    id: 'sheet-pets',
    excelFile: 'nouns-b.xlsx',
    sheetName: 'Pets',
    rowCount: 1,
    mediaReferenceCount: 0,
    validationStatus: 'parsed',
    cardKeyReferences: [{ cardKey: 'chat_fr', sourceRowNumber: 8 }]
  }
]

test('defaults group name to the first included source sheet and rejects same-sheet duplicates', () => {
  let state = createInitialImportPlanState()
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-1', sheetId: 'sheet-animals' },
    sourceSheets
  )
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-1', sheetId: 'sheet-animals' },
    sourceSheets
  )

  expect(state.groups[0].name).toBe('Animals')
  expect(state.groups[0].sheetIds).toEqual(['sheet-animals'])
  expect(groupCardCount(state.groups[0], sourceSheets)).toBe(2)
})

test('detects duplicate card keys within one mobile group and preserves cross-group copies', () => {
  let state = createInitialImportPlanState()
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-1', sheetId: 'sheet-animals' },
    sourceSheets
  )
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-1', sheetId: 'sheet-pets' },
    sourceSheets
  )
  state = importPlanReducer(state, { type: 'add-group' }, sourceSheets)
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-2', sheetId: 'sheet-animals' },
    sourceSheets
  )

  const issues = findDuplicateCardKeyIssues(state.groups, sourceSheets)

  expect(issues).toHaveLength(1)
  expect(issues[0].cardKey).toBe('chat_fr')
  expect(issues[0].sources).toEqual([
    { excelFile: 'nouns-a.xlsx', sheetName: 'Animals', sourceRowNumber: 2 },
    { excelFile: 'nouns-b.xlsx', sheetName: 'Pets', sourceRowNumber: 8 }
  ])
  expect(sheetUsageNames('sheet-animals', state.groups)).toEqual([
    'Group 1: Animals',
    'Group 2: Animals'
  ])
})

test('reorders sheets and updates non-custom group names from the top sheet', () => {
  let state = createInitialImportPlanState()
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-1', sheetId: 'sheet-animals' },
    sourceSheets
  )
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-1', sheetId: 'sheet-pets' },
    sourceSheets
  )
  state = importPlanReducer(
    state,
    { type: 'move-sheet', groupId: 'group-1', sheetId: 'sheet-pets', direction: 'up' },
    sourceSheets
  )

  expect(state.groups[0].sheetIds).toEqual(['sheet-pets', 'sheet-animals'])
  expect(state.groups[0].name).toBe('Pets')
})

test('exports a saved import plan payload with stored source paths', () => {
  let state = createInitialImportPlanState()
  state = importPlanReducer(
    state,
    { type: 'add-sheet-to-group', groupId: 'group-1', sheetId: 'sheet-animals' },
    sourceSheets
  )

  const payload = importPlanPayloadFromState(state, sourceSheets)

  expect(payload.source_excel_files[0]).toMatchObject({
    file_name: 'nouns-a.xlsx',
    stored_path: 'uploads/excel/batch-1/nouns-a.xlsx'
  })
  expect(payload.source_sheets[0]).toMatchObject({
    sheet_id: 'sheet-animals',
    stored_path: 'uploads/excel/batch-1/nouns-a.xlsx'
  })
  expect(payload.mobile_groups[0].sheets[0]).toMatchObject({
    sheet_id: 'sheet-animals',
    stored_path: 'uploads/excel/batch-1/nouns-a.xlsx'
  })
})
