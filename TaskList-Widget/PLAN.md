# Task List Desktop Widget — Implementation Plan

**Status:** v0.3.0 UX implementation written; live DMS runtime acceptance remains.
**Current version:** 0.3.0.
**V1 backend:** Dux Calendar task list, explicitly selected per widget instance.

## Phase 0 — Runtime feasibility

- [x] Implement the plugin-owned CalendarDankBackend instance for explicit task-list IPC operations.
- [x] Use CalendarService.calendars for account/task-list choices; current DMS backend setting is dankcal.
- [x] Route tasks.list and createTask with the selected explicit calendarId.
- [x] Implement complete/reopen through CalendarDankBackend.completeTask.
- [x] DMS discovered the plugin after restart with no component error; CalendarDankBackend is exposed from qs.Services.
- [ ] Verify the extra socket/subscription does not cause unacceptable overhead beside CalendarService's backend.
- [x] Verify tasks.list filters by explicit calendarId: two writable task lists returned 0 and 3 task records, and all returned records matched their requested calendarId.
- [x] User verified task creation and completion from the widget after the Google OAuth client was corrected.
- [ ] Verify Google Tasks scope/re-auth behavior for an older account.
- [ ] Confirm runtime errors and connection state behave correctly during DMS/Dux Calendar restarts.

**Gate:** the v0.1.0 prototype was implemented and its create/complete path was verified by the user. Keep all writes scoped to the selected list; do not add a global-default or local Planner fallback.

## Phase 1 — Desktop UI and settings

- [x] Add TaskListDesktopWidget.qml extending DesktopPluginComponent.
- [x] Add a plugin-owned CalendarDankBackend instance for task IPC.
- [x] Add TaskListDesktopSettings.qml with Account and Task list DDropdown selectors plus card appearance sliders.
- [x] Store taskAccountId and taskCalendarId in per-instance pluginData.
- [x] Show account and task-list name in the widget header.
- [x] Build task rows from installed DMS primitives; do not copy CalendarOverviewCard QML.
- [x] Implement loading, no-list, unavailable, offline, and error states.

**Acceptance:** two instances can select different account/list pairs and show only the corresponding tasks.

## Phase 2 — Initial CRUD and refresh

- [x] List tasks for exactly the chosen calendarId.
- [x] Add task with a required title.
- [x] Toggle complete/incomplete; backend optimistic state is reconciled by a filtered reload on response.
- [x] Edit task title with the selected task's row action and shared Add/Edit form.
- [x] Delete task through a per-row action with explicit confirmation.
- [x] Refresh on backend tasks/calendar/connection changes and on manual refresh.
- [x] Disable writes if Dux Calendar is offline or the saved list is stale.
- [x] Never silently fall back to CalendarService.defaultTaskCalendarId or the local Planner JSON.

### Deferred from v0.2.0
- [ ] Edit due date.
- [ ] Delete undo/restore (current UI confirms before deletion, but does not offer post-delete undo).

**Acceptance:** every CRUD operation affects the selected remote list only and errors are visible.

## Phase 3 — Provider and lifecycle matrix

- [ ] Google account with one task list.
- [ ] Multiple Google task lists under one account.
- [ ] Multiple Google accounts with same-named lists.
- [ ] Google account requiring Tasks scope reauthorization.
- [ ] Microsoft task-capable list if exposed by Dux Calendar.
- [ ] CalDAV VTODO list if exposed by Dux Calendar.
- [ ] Read-only, hidden, sync-disabled, and non-task calendars are excluded or clearly disabled.
- [ ] Two widget instances keep independent settings and task-list state.
- [ ] External changes made through Dux Calendar or another device converge correctly.
- [ ] Dux Calendar disconnect/restart/reconnect, reauthorization, and operation failures leave no false local-only changes.
- [ ] Confirm plugin settings never contain secrets/tokens.

**Current runtime note:** DMS restarted and logged Plugin loaded: desktopTaskList after correcting DActionButton to import from qs.DCommon.Widgets. The user added the widget instance, selected Account + Task list, and confirmed Add and mark done/undone work. Settings choices read CalendarService.calendars, so the DMS global Calendar backend must be dankcal or auto for selectors to populate. The widget itself uses its own CalendarDankBackend instance for explicit-list task operations.

Read-only runtime check: DMS settings currently select `dankcal`, and Dux Calendar reports two writable task-capable lists across two accounts. Explicit `tasks.list` requests returned only tasks from the requested calendarId. The user has since confirmed live Add and completion work after using the correct OAuth client.

## Phase 4 — Packaging and runtime acceptance

- [x] Add plugin.json with desktop type, QML component, settings component, permissions, and minimum DMS requirement.
- [x] Add manifest and component contract tests to DuxPlugins/tests.
- [x] Document Dux Calendar installation and account/task-list prerequisites.
- [x] Add manual install/update instructions using the repo-root source/. copy pattern.
- [ ] Verify plugin discovery, restart, resize, hide/show, remove/re-add, and independent account/list settings in a live DMS session.
- [x] Bump plugin manifest to 0.2.0 for the scroll/Add/Edit/Delete UI contract.
- [ ] Do not bump beyond 0.3.0 until live interaction checks pass.

## Phase 5 — v0.2.0 scroll and task management UI

- [x] Use DMS `DFlickable` for an independently scrollable task viewport; keep Add/Edit form outside the scroll region.
- [x] Place an accent + action beside Refresh in the header.
- [x] Render + as a rounded-square primary surface with a larger icon and tighten header title/account spacing.
- [x] Reuse one inline form for Add and Edit, pre-filling the selected task title for Edit.
- [x] Route edits through the existing Dux Calendar `updateTask` helper.
- [x] Add right-aligned Edit and Delete actions per row.
- [x] Require a row-level confirmation before calling `deleteTask` and provide Cancel.
- [x] Keep task reads filtered to the per-instance calendarId, and preserve all v0.1 appearance/focus/error behaviors.
- [x] Move completed tasks to the bottom optimistically and apply muted grey styling; reload server state on failure.
- [ ] Verify scrolling with at least six live tasks, including the final row and scrollbar behavior.
- [ ] Verify Add, Edit, Delete confirmation, and Delete cancellation against the selected task list.

## Phase 6 — v0.3.0 widget-local drag reorder

- [x] Add a dedicated drag handle per task row using the DMS-style mouse drag target pattern.
- [x] Reorder rows as the dragged row crosses adjacent row midpoints.
- [x] Keep incomplete tasks above completed tasks and allow manual ordering within each group.
- [x] Persist order per widget instance and per calendarId through `DesktopPluginComponent.setData()`.
- [x] Reapply saved order after backend refresh; append unseen/new tasks within their completion group.
- [ ] Verify drag/drop with six tasks in the live widget, including scrolling while not dragging.
- [ ] Verify order survives a manual Refresh and DMS restart.

**Scope boundary:** Dux Calendar 2.1.3 does not expose `tasks.move` in its IPC/provider. The current drag reorder is stored locally in this widget instance only; it does not reorder the upstream Google Tasks list. Cloud-sync order needs a separate Dux Calendar IPC/provider change.

## Deferred

- Direct Google Tasks API integration, if an independently authenticated account is required outside Dux Calendar.
- Cloud backup snapshots/export distinct from live provider sync.
- Cross-account and multi-list views.
- Cloud-synced drag reorder. Google Tasks has a move method, but the current Dux Calendar IPC contract does not expose a widget-facing reorder call; v0.3 only persists a widget-local order.
- Recurrence, nested subtasks, reminders, attachments, and collaboration features.
- Google Keep archive export, only if Workspace admin authorization is available and append-only snapshot behavior is acceptable.

## Open decisions for implementation

1. Use two dependent selectors (Account, Task list) or a single combined label (Task list · Account). Two selectors are clearer, but dynamic SelectionSetting options need runtime validation.
2. Reuse a second CalendarDankBackend instance, or request an upstream shared API on CalendarService to avoid duplicate socket connections.
3. Whether v1 includes due-date editing or starts with title + completion + delete.
4. Whether an explicit local-only backend belongs in a later release; it must remain separate from the cloud-backed selection.
