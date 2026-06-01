import { type DragEvent, useMemo, useReducer, useState } from 'react'

import { createImportPlan } from './importPlanApi'
import {
  createInitialImportPlanState,
  findDuplicateCardKeyIssues,
  groupCardCount,
  importPlanPayloadFromState,
  importPlanReducer,
  selectedTargetGroupExists,
  sheetUsageNames,
  type DuplicateCardKeyIssue,
  type MobileGroup,
  type SourceSheet
} from './importPlanModel'

const SOURCE_SHEET_MIME = 'application/x-french-vocab-source-sheet'

export function ImportPlanBuilder({ sourceSheets }: { sourceSheets: SourceSheet[] }) {
  const [planState, dispatch] = useReducer(
    (state, action) => importPlanReducer(state, action, sourceSheets),
    undefined,
    createInitialImportPlanState
  )

  const sourceSheetById = useMemo(
    () => new Map(sourceSheets.map((sheet) => [sheet.id, sheet])),
    [sourceSheets]
  )
  const duplicateIssues = useMemo(
    () => findDuplicateCardKeyIssues(planState.groups, sourceSheets),
    [planState.groups, sourceSheets]
  )
  const mappedSheetCount = planState.groups.reduce(
    (total, group) => total + group.sheetIds.length,
    0
  )
  const selectedTargetGroup = planState.groups.find(
    (group) => group.id === planState.selectedTargetGroupId
  )
  const [planName, setPlanName] = useState('Current Upload Plan')
  const [saveState, setSaveState] = useState<'idle' | 'saving' | 'saved' | 'error'>('idle')
  const [saveMessage, setSaveMessage] = useState('')

  const addSheetToGroup = (groupId: string, sheetId: string) => {
    dispatch({ type: 'add-sheet-to-group', groupId, sheetId })
  }

  const handleSheetDragStart = (event: DragEvent<HTMLElement>, sheetId: string) => {
    event.dataTransfer.setData(SOURCE_SHEET_MIME, sheetId)
    event.dataTransfer.setData('text/plain', sheetId)
    event.dataTransfer.effectAllowed = 'copy'
  }

  const handleGroupDrop = (event: DragEvent<HTMLElement>, groupId: string) => {
    event.preventDefault()
    const sheetId =
      event.dataTransfer.getData(SOURCE_SHEET_MIME) || event.dataTransfer.getData('text/plain')
    if (sheetId) {
      addSheetToGroup(groupId, sheetId)
    }
  }

  const handleSavePlan = async () => {
    setSaveState('saving')
    setSaveMessage('')
    try {
      const payload = importPlanPayloadFromState(planState, sourceSheets)
      const saved = await createImportPlan(planName.trim() || 'Current Upload Plan', payload)
      setSaveState('saved')
      setSaveMessage(`${saved.plan_name} saved`)
    } catch (error) {
      setSaveState('error')
      setSaveMessage(error instanceof Error ? error.message : 'Import plan could not be saved.')
    }
  }

  return (
    <section className="panel import-plan-builder" aria-labelledby="import-plan-builder-title">
      <div className="panel-header plan-builder-header">
        <div>
          <p className="eyebrow">Mobile group mapping</p>
          <h3 id="import-plan-builder-title">Sheet to Mobile Group Builder</h3>
        </div>
        <div className="plan-summary" aria-label="Import plan summary">
          <span className="status-chip status-chip-success">{planState.groups.length} groups</span>
          <span className="status-chip status-chip-success">{mappedSheetCount} mapped sheets</span>
          <span
            className={
              duplicateIssues.length
                ? 'status-chip status-chip-error'
                : 'status-chip status-chip-success'
            }
          >
            {duplicateIssues.length} duplicate keys
          </span>
        </div>
      </div>

      <div className="plan-toolbar">
        <button
          className="primary-action"
          onClick={() => dispatch({ type: 'add-group' })}
          type="button"
        >
          Add Mobile Group
        </button>
        <label className="target-group-control">
          <span>Target group</span>
          <select
            aria-label="Target mobile group"
            onChange={(event) =>
              dispatch({ type: 'select-target-group', groupId: event.currentTarget.value })
            }
            value={
              selectedTargetGroupExists(planState)
                ? planState.selectedTargetGroupId
                : planState.groups[0].id
            }
          >
            {planState.groups.map((group, index) => (
              <option key={group.id} value={group.id}>
                {`Group ${index + 1}: ${group.name}`}
              </option>
            ))}
          </select>
        </label>
        <span className="plan-live-region" role="status" aria-live="polite">
          {planState.notice}
        </span>
        <label className="target-group-control">
          <span>Plan name</span>
          <input
            aria-label="Saved import plan name"
            onChange={(event) => setPlanName(event.currentTarget.value)}
            value={planName}
          />
        </label>
        <button
          className="secondary-action"
          disabled={mappedSheetCount === 0 || saveState === 'saving'}
          onClick={() => {
            void handleSavePlan()
          }}
          type="button"
        >
          {saveState === 'saving' ? 'Saving Plan' : 'Save Plan'}
        </button>
        {saveMessage ? (
          <span
            className={
              saveState === 'error' ? 'status-chip status-chip-error' : 'status-chip status-chip-success'
            }
            role="status"
          >
            {saveMessage}
          </span>
        ) : null}
      </div>

      <div className="plan-builder-grid">
        <section className="mobile-groups-panel" aria-label="Mobile Groups panel">
          <div className="subsection-heading">
            <h4>Mobile Groups</h4>
            <span>{groupCardTotal(planState.groups, sourceSheets)} estimated cards</span>
          </div>
          <div className="mobile-group-list">
            {planState.groups.map((group, index) => (
              <MobileGroupCard
                duplicateIssues={duplicateIssues.filter((issue) => issue.groupId === group.id)}
                group={group}
                groupIndex={index}
                groupsCount={planState.groups.length}
                key={group.id}
                onDelete={() => {
                  if (window.confirm(`Delete ${group.name}?`)) {
                    dispatch({ type: 'delete-group', groupId: group.id })
                  }
                }}
                onDropSheet={(event) => handleGroupDrop(event, group.id)}
                onMoveSheet={(sheetId, direction) =>
                  dispatch({ type: 'move-sheet', groupId: group.id, sheetId, direction })
                }
                onNormalizeName={() =>
                  dispatch({ type: 'normalize-group-name', groupId: group.id })
                }
                onRemoveSheet={(sheetId) =>
                  dispatch({ type: 'remove-sheet-from-group', groupId: group.id, sheetId })
                }
                onRename={(name) =>
                  dispatch({ type: 'rename-group', groupId: group.id, name })
                }
                sourceSheetById={sourceSheetById}
                sourceSheets={sourceSheets}
              />
            ))}
          </div>
        </section>

        <section className="source-sheets-panel" aria-label="Source Sheets panel">
          <div className="subsection-heading">
            <h4>Source Sheets</h4>
            <span>{sourceSheets.length} available sheets</span>
          </div>
          {sourceSheets.length ? (
            <div className="source-sheet-list" role="list">
              {sourceSheets.map((sheet) => {
                const usageNames = sheetUsageNames(sheet.id, planState.groups)
                const isAlreadyInTarget =
                  selectedTargetGroup?.sheetIds.includes(sheet.id) ?? false

                return (
                  <SourceSheetRow
                    isAddDisabled={!selectedTargetGroup || isAlreadyInTarget}
                    key={sheet.id}
                    onAdd={() => {
                      if (selectedTargetGroup) {
                        addSheetToGroup(selectedTargetGroup.id, sheet.id)
                      }
                    }}
                    onDragStart={(event) => handleSheetDragStart(event, sheet.id)}
                    selectedTargetName={selectedTargetGroup?.name ?? 'No group'}
                    sheet={sheet}
                    usageNames={usageNames}
                  />
                )
              })}
            </div>
          ) : (
            <div className="empty-state">No parsed source sheets</div>
          )}
        </section>
      </div>

      <DuplicateIssuesPanel duplicateIssues={duplicateIssues} />
    </section>
  )
}

function MobileGroupCard({
  duplicateIssues,
  group,
  groupIndex,
  groupsCount,
  onDelete,
  onDropSheet,
  onMoveSheet,
  onNormalizeName,
  onRemoveSheet,
  onRename,
  sourceSheetById,
  sourceSheets
}: {
  duplicateIssues: DuplicateCardKeyIssue[]
  group: MobileGroup
  groupIndex: number
  groupsCount: number
  onDelete: () => void
  onDropSheet: (event: DragEvent<HTMLElement>) => void
  onMoveSheet: (sheetId: string, direction: 'up' | 'down') => void
  onNormalizeName: () => void
  onRemoveSheet: (sheetId: string) => void
  onRename: (name: string) => void
  sourceSheetById: Map<string, SourceSheet>
  sourceSheets: SourceSheet[]
}) {
  const hasDuplicateIssues = duplicateIssues.length > 0
  const cardCount = groupCardCount(group, sourceSheets)

  return (
    <article
      aria-label={`Mobile Group ${groupIndex + 1}: ${group.name}`}
      className="mobile-group-card"
      data-has-error={hasDuplicateIssues ? 'true' : 'false'}
      onDragOver={(event) => {
        event.preventDefault()
        event.dataTransfer.dropEffect = 'copy'
      }}
      onDrop={onDropSheet}
    >
      <div className="mobile-group-card-header">
        <div>
          <span className="group-number">{`Group ${groupIndex + 1}`}</span>
          <label className="group-name-field">
            <span className="sr-only">{`Group ${groupIndex + 1} name`}</span>
            <input
              aria-label={`Group ${groupIndex + 1} name`}
              onBlur={onNormalizeName}
              onChange={(event) => onRename(event.currentTarget.value)}
              value={group.name}
            />
          </label>
        </div>
        <div className="group-status-stack">
          <span
            className={
              hasDuplicateIssues
                ? 'status-chip status-chip-error'
                : 'status-chip status-chip-success'
            }
          >
            {hasDuplicateIssues ? 'Needs fixes' : 'Valid'}
          </span>
          <span>{`${cardCount} cards`}</span>
        </div>
      </div>

      <ol className="group-sheet-list" aria-label={`${group.name} included source sheets`}>
        {group.sheetIds.length ? (
          group.sheetIds.map((sheetId, sheetIndex) => {
            const sheet = sourceSheetById.get(sheetId)
            if (!sheet) {
              return null
            }

            return (
              <li className="group-sheet-item" key={sheetId}>
                <div className="group-sheet-main">
                  <strong>{sheet.sheetName}</strong>
                  <span>{`${sheet.excelFile} / ${sheet.rowCount} rows`}</span>
                </div>
                <div className="sheet-order-actions" aria-label={`${sheet.sheetName} actions`}>
                  <button
                    className="mini-action"
                    disabled={sheetIndex === 0}
                    onClick={() => onMoveSheet(sheetId, 'up')}
                    type="button"
                  >
                    Up
                  </button>
                  <button
                    className="mini-action"
                    disabled={sheetIndex === group.sheetIds.length - 1}
                    onClick={() => onMoveSheet(sheetId, 'down')}
                    type="button"
                  >
                    Down
                  </button>
                  <button
                    className="mini-action danger-action"
                    onClick={() => onRemoveSheet(sheetId)}
                    type="button"
                  >
                    Remove
                  </button>
                </div>
              </li>
            )
          })
        ) : (
          <li className="group-empty-row">No source sheets</li>
        )}
      </ol>

      <button
        className="secondary-action delete-group-action"
        disabled={groupsCount === 1}
        onClick={onDelete}
        type="button"
      >
        Delete Group
      </button>
    </article>
  )
}

function SourceSheetRow({
  isAddDisabled,
  onAdd,
  onDragStart,
  selectedTargetName,
  sheet,
  usageNames
}: {
  isAddDisabled: boolean
  onAdd: () => void
  onDragStart: (event: DragEvent<HTMLElement>) => void
  selectedTargetName: string
  sheet: SourceSheet
  usageNames: string[]
}) {
  return (
    <article
      aria-label={`Source sheet ${sheet.sheetName} from ${sheet.excelFile}`}
      className="source-sheet-row"
      draggable
      onDragStart={onDragStart}
      role="listitem"
    >
      <div className="source-sheet-main">
        <strong>{sheet.sheetName}</strong>
        <span>{sheet.excelFile}</span>
      </div>
      <dl className="source-sheet-facts">
        <div>
          <dt>Rows</dt>
          <dd>{sheet.rowCount}</dd>
        </div>
        <div>
          <dt>Card keys</dt>
          <dd>{sheet.cardKeyReferences.length}</dd>
        </div>
        <div>
          <dt>Media refs</dt>
          <dd>{sheet.mediaReferenceCount}</dd>
        </div>
      </dl>
      <div className="source-sheet-status">
        <span className={statusChipClass(sheet.validationStatus)}>
          {sheet.validationStatus === 'parsed' ? 'Parsed' : sheet.validationStatus}
        </span>
        <span className="usage-badge">
          {usageNames.length ? `Used in: ${usageNames.join(', ')}` : 'Unused'}
        </span>
      </div>
      <button className="secondary-action" disabled={isAddDisabled} onClick={onAdd} type="button">
        {isAddDisabled ? 'Already in target' : `Add to ${selectedTargetName}`}
      </button>
    </article>
  )
}

function DuplicateIssuesPanel({
  duplicateIssues
}: {
  duplicateIssues: DuplicateCardKeyIssue[]
}) {
  return (
    <section
      aria-label="Import plan duplicate card key validation"
      className="plan-validation-panel"
      role={duplicateIssues.length ? 'alert' : undefined}
    >
      <div className="subsection-heading">
        <h4>Build Readiness</h4>
        <span
          className={
            duplicateIssues.length
              ? 'status-chip status-chip-error'
              : 'status-chip status-chip-success'
          }
        >
          {duplicateIssues.length ? 'Build blocked' : 'No blocking group duplicates'}
        </span>
      </div>
      {duplicateIssues.length ? (
        <div className="duplicate-issue-list">
          {duplicateIssues.map((issue) => (
            <article
              className="duplicate-issue"
              key={`${issue.groupId}-${issue.cardKey}`}
              aria-label={`duplicate_card_key_in_group ${issue.cardKey}`}
            >
              <div>
                <span className="issue-type">duplicate_card_key_in_group</span>
                <strong>{issue.cardKey}</strong>
                <p>{issue.groupName}</p>
              </div>
              <ul>
                {issue.sources.map((source) => (
                  <li
                    key={`${source.excelFile}-${source.sheetName}-${source.sourceRowNumber}`}
                  >
                    {`${source.excelFile} / ${source.sheetName} / Row ${source.sourceRowNumber}`}
                  </li>
                ))}
              </ul>
            </article>
          ))}
        </div>
      ) : (
        <div className="empty-state">No duplicate card_key inside a mobile group</div>
      )}
    </section>
  )
}

function groupCardTotal(groups: MobileGroup[], sourceSheets: SourceSheet[]): number {
  return groups.reduce((total, group) => total + groupCardCount(group, sourceSheets), 0)
}

function statusChipClass(status: SourceSheet['validationStatus']): string {
  if (status === 'error') {
    return 'status-chip status-chip-error'
  }
  if (status === 'warning') {
    return 'status-chip status-chip-warning'
  }
  return 'status-chip status-chip-success'
}
