import type { ImportPlanPayload } from './importPlanApi'

export type CardKeyReference = {
  cardKey: string
  sourceRowNumber: number
}

export type SourceSheet = {
  id: string
  excelFile: string
  storedPath?: string | null
  sheetName: string
  rowCount: number
  mediaReferenceCount: number
  validationStatus: 'parsed' | 'warning' | 'error'
  cardKeyReferences: CardKeyReference[]
}

export type MobileGroup = {
  id: string
  name: string
  sheetIds: string[]
  isNameCustom: boolean
}

export type ImportPlanState = {
  groups: MobileGroup[]
  selectedTargetGroupId: string
  notice: string
}

export type DuplicateCardKeyIssue = {
  groupId: string
  groupName: string
  cardKey: string
  sources: Array<{
    excelFile: string
    sheetName: string
    sourceRowNumber: number
  }>
}

export type ImportPlanAction =
  | { type: 'add-group' }
  | { type: 'delete-group'; groupId: string }
  | { type: 'rename-group'; groupId: string; name: string }
  | { type: 'normalize-group-name'; groupId: string }
  | { type: 'select-target-group'; groupId: string }
  | { type: 'add-sheet-to-group'; groupId: string; sheetId: string }
  | { type: 'remove-sheet-from-group'; groupId: string; sheetId: string }
  | { type: 'move-sheet'; groupId: string; sheetId: string; direction: 'up' | 'down' }

export function createInitialImportPlanState(): ImportPlanState {
  return {
    groups: [createGroup(1)],
    selectedTargetGroupId: 'group-1',
    notice: 'Import plan ready'
  }
}

export function importPlanReducer(
  state: ImportPlanState,
  action: ImportPlanAction,
  sourceSheets: SourceSheet[]
): ImportPlanState {
  switch (action.type) {
    case 'add-group': {
      const group = createGroup(nextGroupNumber(state.groups))
      return {
        ...state,
        groups: [...state.groups, group],
        selectedTargetGroupId: group.id,
        notice: `${group.name} added`
      }
    }
    case 'delete-group': {
      if (state.groups.length === 1) {
        return {
          ...state,
          notice: 'Keep at least one mobile group'
        }
      }

      const groups = state.groups.filter((group) => group.id !== action.groupId)
      return {
        ...state,
        groups,
        selectedTargetGroupId: groups.some((group) => group.id === state.selectedTargetGroupId)
          ? state.selectedTargetGroupId
          : groups[0].id,
        notice: 'Mobile group deleted'
      }
    }
    case 'rename-group': {
      return {
        ...state,
        groups: state.groups.map((group) =>
          group.id === action.groupId
            ? {
                ...group,
                name: action.name,
                isNameCustom: true
              }
            : group
        ),
        notice: 'Group name updated'
      }
    }
    case 'normalize-group-name': {
      return {
        ...state,
        groups: state.groups.map((group, index) =>
          group.id === action.groupId ? normalizeGroupName(group, index, sourceSheets) : group
        )
      }
    }
    case 'select-target-group': {
      if (!state.groups.some((group) => group.id === action.groupId)) {
        return state
      }

      return {
        ...state,
        selectedTargetGroupId: action.groupId
      }
    }
    case 'add-sheet-to-group': {
      const sheet = sourceSheets.find((sourceSheet) => sourceSheet.id === action.sheetId)
      if (!sheet) {
        return {
          ...state,
          notice: 'Source sheet is no longer available'
        }
      }

      let wasDuplicate = false
      const groups = state.groups.map((group, index) => {
        if (group.id !== action.groupId) {
          return group
        }

        if (group.sheetIds.includes(action.sheetId)) {
          wasDuplicate = true
          return group
        }

        const nextGroup = {
          ...group,
          sheetIds: [...group.sheetIds, action.sheetId]
        }
        return normalizeGroupName(nextGroup, index, sourceSheets)
      })

      return {
        ...state,
        groups,
        notice: wasDuplicate
          ? `${sheet.sheetName} is already in this mobile group`
          : `${sheet.sheetName} added to mobile group`
      }
    }
    case 'remove-sheet-from-group': {
      const groups = state.groups.map((group, index) => {
        if (group.id !== action.groupId) {
          return group
        }

        const nextGroup = {
          ...group,
          sheetIds: group.sheetIds.filter((sheetId) => sheetId !== action.sheetId)
        }
        return normalizeGroupName(nextGroup, index, sourceSheets)
      })
      return {
        ...state,
        groups,
        notice: 'Source sheet removed'
      }
    }
    case 'move-sheet': {
      const groups = state.groups.map((group, index) => {
        if (group.id !== action.groupId) {
          return group
        }

        const currentIndex = group.sheetIds.indexOf(action.sheetId)
        if (currentIndex === -1) {
          return group
        }

        const nextIndex = action.direction === 'up' ? currentIndex - 1 : currentIndex + 1
        if (nextIndex < 0 || nextIndex >= group.sheetIds.length) {
          return group
        }

        const sheetIds = [...group.sheetIds]
        const [sheetId] = sheetIds.splice(currentIndex, 1)
        sheetIds.splice(nextIndex, 0, sheetId)

        return normalizeGroupName({ ...group, sheetIds }, index, sourceSheets)
      })

      return {
        ...state,
        groups,
        notice: 'Sheet order updated'
      }
    }
    default:
      return state
  }
}

export function findDuplicateCardKeyIssues(
  groups: MobileGroup[],
  sourceSheets: SourceSheet[]
): DuplicateCardKeyIssue[] {
  const sourceSheetById = new Map(sourceSheets.map((sheet) => [sheet.id, sheet]))
  const issues: DuplicateCardKeyIssue[] = []

  groups.forEach((group) => {
    const cardLocations = new Map<
      string,
      Array<{ excelFile: string; sheetName: string; sourceRowNumber: number }>
    >()

    group.sheetIds.forEach((sheetId) => {
      const sheet = sourceSheetById.get(sheetId)
      if (!sheet) {
        return
      }

      sheet.cardKeyReferences.forEach((reference) => {
        const locations = cardLocations.get(reference.cardKey) ?? []
        locations.push({
          excelFile: sheet.excelFile,
          sheetName: sheet.sheetName,
          sourceRowNumber: reference.sourceRowNumber
        })
        cardLocations.set(reference.cardKey, locations)
      })
    })

    cardLocations.forEach((sources, cardKey) => {
      if (sources.length <= 1) {
        return
      }

      issues.push({
        groupId: group.id,
        groupName: group.name,
        cardKey,
        sources
      })
    })
  })

  return issues
}

export function groupCardCount(group: MobileGroup, sourceSheets: SourceSheet[]): number {
  const sourceSheetById = new Map(sourceSheets.map((sheet) => [sheet.id, sheet]))
  return group.sheetIds.reduce((total, sheetId) => {
    return total + (sourceSheetById.get(sheetId)?.rowCount ?? 0)
  }, 0)
}

export function importPlanPayloadFromState(
  state: ImportPlanState,
  sourceSheets: SourceSheet[]
): ImportPlanPayload {
  const sourceSheetById = new Map(sourceSheets.map((sheet) => [sheet.id, sheet]))
  const selectedSheets = state.groups.flatMap((group) =>
    group.sheetIds
      .map((sheetId) => sourceSheetById.get(sheetId))
      .filter((sheet): sheet is SourceSheet => Boolean(sheet))
  )
  const sourceFileEntries = new Map<string, SourceSheet>()
  selectedSheets.forEach((sheet) => {
    sourceFileEntries.set(sheet.storedPath ?? sheet.excelFile, sheet)
  })

  return {
    source_excel_files: Array.from(sourceFileEntries.entries()).map(([fileKey, sheet], index) => ({
      file_id: `excel-${index + 1}`,
      file_name: sheet.excelFile,
      sheet_count: selectedSheets.filter(
        (candidate) => (candidate.storedPath ?? candidate.excelFile) === fileKey
      ).length,
      ...(sheet.storedPath ? { stored_path: sheet.storedPath } : {})
    })),
    source_sheets: selectedSheets.map((sheet) => ({
      sheet_id: sheet.id,
      excel_file_name: sheet.excelFile,
      sheet_name: sheet.sheetName,
      row_count: sheet.rowCount,
      validation_status: sheet.validationStatus,
      ...(sheet.storedPath ? { stored_path: sheet.storedPath } : {})
    })),
    mobile_groups: state.groups.map((group, groupIndex) => ({
      group_id: group.id,
      group_name: group.name,
      sort_order: groupIndex + 1,
      sheets: group.sheetIds
        .map((sheetId) => sourceSheetById.get(sheetId))
        .filter((sheet): sheet is SourceSheet => Boolean(sheet))
        .map((sheet, sheetIndex) => ({
          sheet_id: sheet.id,
          excel_file_name: sheet.excelFile,
          sheet_name: sheet.sheetName,
          sheet_order: sheetIndex + 1,
          row_count: sheet.rowCount,
          ...(sheet.storedPath ? { stored_path: sheet.storedPath } : {})
        }))
    })),
    validation_summary: {
      error_count: selectedSheets.filter((sheet) => sheet.validationStatus === 'error').length,
      warning_count: selectedSheets.filter((sheet) => sheet.validationStatus === 'warning').length,
      info_count: 0
    }
  }
}

export function sheetUsageNames(sheetId: string, groups: MobileGroup[]): string[] {
  return groups
    .map((group, index) => ({ group, index }))
    .filter(({ group }) => group.sheetIds.includes(sheetId))
    .map(({ group, index }) => `Group ${index + 1}: ${group.name.trim() || group.id}`)
}

export function selectedTargetGroupExists(state: ImportPlanState): boolean {
  return state.groups.some((group) => group.id === state.selectedTargetGroupId)
}

function createGroup(number: number): MobileGroup {
  return {
    id: `group-${number}`,
    name: `Group ${number}`,
    sheetIds: [],
    isNameCustom: false
  }
}

function nextGroupNumber(groups: MobileGroup[]): number {
  const usedNumbers = groups
    .map((group) => Number(group.id.replace('group-', '')))
    .filter((value) => Number.isInteger(value))
  return Math.max(0, ...usedNumbers) + 1
}

function normalizeGroupName(
  group: MobileGroup,
  zeroBasedIndex: number,
  sourceSheets: SourceSheet[]
): MobileGroup {
  if (group.isNameCustom && group.name.trim()) {
    return group
  }

  const sourceSheetById = new Map(sourceSheets.map((sheet) => [sheet.id, sheet]))
  const firstSheet = group.sheetIds.length ? sourceSheetById.get(group.sheetIds[0]) : null
  return {
    ...group,
    name: firstSheet?.sheetName ?? `Group ${zeroBasedIndex + 1}`,
    isNameCustom: false
  }
}
