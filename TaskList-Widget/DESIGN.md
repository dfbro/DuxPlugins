# Task List Desktop Widget — Design

**Status:** v0.3.0 UI implemented; live drag interaction verification is pending.
**Research date:** 2026-12-04.
**Target:** DMS desktop plugin using Quickshell/QML and Dux Calendar local IPC.

## 1. Decision

**V1 should use Dux Calendar task lists with per-widget account and task-list selection.** Do not build a standalone Google Keep API client for v1.

Dux Calendar already manages provider accounts, OAuth tokens, task-list discovery, sync, and task CRUD. Its Google provider creates a Google Tasks service using the connected account's token source. It discovers remote Google task lists, maps them to local calendar records marked as holding VTODO tasks, and implements list/create/update/delete operations. The TaskList widget should reuse that account and service.

### Keep, Tasks, and backup are different concerns

Google Keep API is not an appropriate live, interactive task-list API. Google's current API guide frames it as an enterprise-administration API for managing Keep notes, with admin-approved OAuth or domain-wide delegation. A Keep list item has a checked boolean, but the Note resource documents only create, get, list, and delete methods. There is no documented notes.update operation to toggle a checked item or edit an existing note. Keep could be explored as a one-way archive/export destination, not as the live task database.

Google Tasks API is designed for mutable task lists. Its task-list resource supports list/get/insert/update/delete; task resources support list/get/insert/update/patch/move/delete/clear. It supports read-only and full task CRUD OAuth scopes. Dux Calendar already implements this API behind its account/provider system; a direct Tasks API implementation in the widget would duplicate authentication, token lifecycle, sync, and error handling.

Cloud sync is not the same thing as backup. With Dux Calendar + Google Tasks, the provider syncs task changes to the Google account and back. That gives a cloud-backed task source, but it is not a versioned backup or snapshot-retention system. V1 should describe this accurately as provider sync. A future backup feature should be a separate explicit export/snapshot operation, with a defined destination, retention, restore, and duplicate policy. Do not market the normal provider sync as a backup.

## 2. Verified existing contracts

### 2.1 Dux Calendar calendar and account metadata

The Dux Calendar calendars.list response contains:

| Field | Use |
|---|---|
| id | Local Dux Calendar calendar/task-list ID; use as the taskListId and write target |
| name | User-visible task-list name |
| accountId | Connected account ID that owns this list |
| accountName | Human-readable account identity |
| accountKind | Provider kind (Google, Microsoft, CalDAV, etc.) |
| holdsTasks | Whether the calendar supports VTODO/task items |
| readOnly | Exclude from write selection |
| hidden | Exclude from normal selection or show disabled if already selected |
| syncDisabled | Exclude from normal selection or show a warning |

Dux Calendar's Google provider discovers task lists through Google Tasks Tasklists.List and associates each list with the connected account. The underlying IPC maps accountId, accountName, accountKind, and holdsTasks onto each calendar entry.

### 2.2 Dux Calendar task IPC

The local IPC contract includes:

| Method | Important parameters | Widget action |
|---|---|---|
| tasks.list | calendarId, includeCompleted, limit, offset | Load only the selected task list |
| tasks.create | required calendarId and summary; optional description, due, allDay, etc. | Add task to selected list |
| tasks.update | required id; optional summary, description, due, status, etc. | Edit task |
| tasks.complete | id and completed boolean | Mark complete/reopen |
| tasks.delete | id | Delete task |

The Dux Calendar IPC registry and handlers route writes by calendarId. The widget must always pass its selected taskListId explicitly.

### 2.3 Existing DMS task behavior and why not to reuse its convenience API directly

DMS CalendarService currently wraps a private CalendarDankBackend instance. Its addTaskForDate convenience function uses CalendarDankBackend.defaultTaskCalendar(), which reads SettingsData.defaultTaskCalendarId (a global setting). When no remote default is selected, CalendarService stores tasks in a local JSON Planner file at ~/.config/niri-calendar-todo/tasks.json.

That behavior is correct for the shared Calendar dashboard's global default, but wrong for a widget that promises an account/list selected per instance. Do not call CalendarService.addTaskForDate() for widget writes. It can route to a different account or to local-only storage without reflecting the selected widget target.

The CalendarDankBackend QML type itself exposes taskCalendars(), tasks, tasksByDate, sendRequest(), createTask(), updateTask(), completeTask(), deleteTask(), and a local socket subscription. It is a reusable candidate, but it is a child object inside CalendarService, not a globally accessible child. A plugin may instantiate the QML type directly, but that creates another request/subscription socket connection. Phase 0 must measure whether that is acceptable. If not, the better upstream change is a small public explicit-calendarId task API on CalendarService or a shared Dux Calendar service singleton. Do not copy the QML backend implementation into this repository.

## 3. Reusable DMS / Quickshell components

Use installed DMS types and styling. Avoid forking or copying DMS QML.

| Existing component/type | Intended use |
|---|---|
| DesktopPluginComponent | Desktop host, instanceData, pluginData, resize/edit integration |
| PluginSettings | Per-plugin/per-instance settings surface and load/save |
| SelectionSetting | Account and task-list dropdowns; supports object options with label/value |
| Card / StyledRect | Card and list-row surfaces |
| StyledText | Header, task text, account label, empty/error state |
| DTextField | Add/edit input |
| DActionButton / DIcon | Complete, edit, delete, refresh |
| StateLayer / FocusRing | Row interactions and keyboard accessibility |
| DDivider | List grouping and footer separation |
| DFlickable | Independently scrollable task-list viewport with DMS scrollbar styling |

CalendarOverviewCard.qml is a behavior reference, not a reusable exported task-list control. Its EventRow is a local component scoped to that file. Recompose a task row from the installed DMS primitives; do not import or copy the calendar grid and event card.

## 4. Proposed component architecture

    TaskListDesktopWidget.qml (DesktopPluginComponent)
    ├── TaskListHeader.qml
    │   ├── selected list title
    │   ├── account/provider label
    │   └── refresh/status action
    ├── TaskListContent.qml
    │   ├── loading / empty / offline / error states
    │   ├── TaskRow.qml × N
    │   └── add-task DTextField
    ├── TaskListDesktopSettings.qml (PluginSettings)
    │   ├── Account DDropdown
    │   ├── Task-list DDropdown
    │   ├── Card opacity SliderSetting
    │   └── Corner radius SliderSetting
    └── DankCalendarTaskProvider.qml
        └── CalendarDankBackend (installed DMS QML type; feasibility-gated)

Keep presentation independent from provider implementation. Proposed provider interface:

    state, connected, lastError
    accounts() -> AccountOption[]
    taskLists(accountId) -> TaskListOption[]
    listTasks(taskListId, includeCompleted) -> Result<Task[]>
    createTask(taskListId, fields) -> Result<Task>
    updateTask(taskId, fields) -> Result<Task>
    setCompleted(taskId, completed) -> Result<Task>
    deleteTask(taskId) -> Result<void>
    refresh()

Normalized models:

**AccountOption**
- id
- displayName
- providerKind

**TaskListOption**
- id
- accountId
- accountName
- providerKind
- title
- readOnly
- hidden
- syncDisabled
- holdsTasks

**Task**
- id
- taskListId
- title
- description
- due
- allDay
- status
- completed
- priority
- updatedAt (when exposed by provider)

Use stable opaque IDs. Names are display-only and may collide or be renamed.

## 5. Per-instance selection model

The edit UI exposes two dependent selectors:

1. **Account** — distinct accountId values derived from calendars where holdsTasks is true, readOnly is false, hidden is false, and syncDisabled is false.
2. **Task list** — task-capable calendars filtered to the selected accountId with the same writable/visible/sync-enabled conditions.

Persist taskAccountId and taskCalendarId in the desktop widget's own pluginData via PluginSettings. The current settings UI uses DDropdown controls populated from CalendarService.calendars, because that singleton already exposes the connected Dux Calendar task-capable calendars in this user's configured Dux Calendar backend mode. The selected taskCalendarId is the write target.

When account selection changes:
- Clear taskCalendarId if it does not belong to the new account.
- Reload task-list choices.
- Require a task-list selection before enabling writes.

When a saved account/list is missing, read-only, hidden, sync-disabled, or no longer task-capable:
- Show an unavailable state and identify the reason.
- Disable writes.
- Do not silently choose SettingsData.defaultTaskCalendarId, the first available list, or local Planner JSON.

A combined account/list dropdown may be simpler in a future revision, but the current implementation keeps the two controls separate. Task-list options are filtered by selectedAccountId.

## 6. Task CRUD and synchronization

### V1 implemented scope
- List tasks for exactly one chosen taskCalendarId through tasks.list with an explicit calendarId parameter.
- Include completed and incomplete tasks.
- Create a task with a required title.
- Toggle complete/incomplete using the Dux Calendar tasks.complete path.
- Refresh on backend task/calendar/connection changes and with a manual refresh action.
- Show the selected account and task list in the header.
- Per-instance card opacity (default 80%) and radius (default 28 px), plus inherited global blur through WindowBlur targeting QsWindow.window.

### Deferred from v1
- Edit title and due date.
- Delete task with undo or deliberate confirmation.
- Completed-task filter and more advanced sorting.
- Retry/backoff and richer stale-account reauthorization guidance.

### Not in v1
- Cross-account or multi-list aggregation.
- Cloud-synced drag reorder: the Dux Calendar IPC contract currently used by DMS exposes list/create/update/complete/delete, but the bridge does not expose a reorder method. Google Tasks API has a move method, but Dux Calendar does not yet expose it through this widget-facing contract. V0.3 therefore implements widget-local order instead.
- Recurrence editor, nested subtasks, reminders, attachments, tags, and collaboration controls until capability parity across providers is known.
- Google Keep as a live provider.

### State and failure behavior
- Connecting: Dux Calendar socket is connecting.
- Dux Calendar not installed/not running: show dependency state and a launch action where available.
- No accounts/task lists: explain that no writable task-capable list exists.
- Selection incomplete: require account and task-list choices.
- Stale selection: saved account/list was deleted, hidden, disabled, or is no longer writable.
- Reauthorization needed: direct user to Dux Calendar account settings; never ask for tokens or client secrets in widget settings.
- Offline/provider unavailable: optionally display last successful cached read-only data, but disable writes and state that sync is unavailable.
- Operation failed: surface provider error and revert optimistic UI state when the backend rejects a change.

## 7. Sync, backup, and restore semantics

**V1 cloud sync**
- The selected Dux Calendar task list is the sole source of truth.
- Dux Calendar's provider sync replicates changes with the connected service. For a Google account, that service is Google Tasks; other Dux Calendar providers may expose task lists if their account/provider supports VTODO.
- The widget does not maintain a competing shadow task database.
- A task operation must fail visibly if the selected provider/list is unavailable; no silent local fallback.

**Future backup/export**
- Treat backup as a separate feature from provider sync.
- Candidate v2: user-triggered JSON snapshot export to a chosen path, with optional automatic snapshots and retention policy.
- A cloud archive destination (e.g. Google Drive or another file-sync service) would require a separate provider decision and auth scope. It must preserve list/account IDs, timestamps, completion, due date, and provider identity.
- Restore must be explicit and include duplicate detection, conflict handling, and a preview before writes.
- Google Keep could be considered only for one-way archive snapshots if a Workspace admin-authorized integration is acceptable. With no documented note update method, repeated snapshots would need to create new notes, leading to retention/cleanup concerns. Do not use Keep as the live database.
- Google Tasks itself is the live task service, not a versioned backup archive.

## 8. Credentials and privacy
- Persist only accountId and taskCalendarId in widget settings.
- Dux Calendar owns OAuth, refresh tokens, provider secrets, and system-keyring persistence.
- Do not store OAuth tokens, service-account JSON, client secrets, or raw credentials in QML, plugin.json, settings, logs, or Git.
- A future direct Google Tasks provider should use tasks.readonly for read-only access or tasks for task CRUD, with user OAuth and keyring storage. Google documents that OAuth consent and app verification may be required for public apps requesting user data.
- Do not use Keep service-account domain-wide delegation for a personal desktop widget; that is an administrator-controlled enterprise integration model.

## 9. Provider comparison

| Option | Interactive CRUD | Account choice | Setup | Decision |
|---|---|---|---|---|
| Dux Calendar task lists | Yes through existing IPC | Per widget using accountId + calendarId | Connect account once in Dux Calendar | **V1** |
| Direct Google Tasks API | Yes | Widget would manage Google OAuth accounts | Google Cloud API + OAuth client, scopes, token lifecycle | Later only if independent accounts are required |
| Google Keep API | Create/get/list/delete notes; no documented note update | Enterprise admin-approved access | Workspace admin / OAuth or domain-wide delegation | Archive-only idea, not v1 |
| DMS local Planner JSON | Local CRUD only | No cloud account | Local file | Not cloud backup |

## 10. Risks and feasibility spikes
1. Runtime-check that CalendarDankBackend is importable from plugin QML and measure the effect of the additional socket/subscription beside CalendarService's backend. The implementation currently creates one plugin-owned CalendarDankBackend for filtered task operations; settings choices come from CalendarService.calendars.
2. Verify account/calendar metadata refreshes when accounts are added, removed, reauthorized, or renamed.
3. Verify Google Tasks scope is present. Dux Calendar's Google provider notes that older account tokens may lack Tasks scope; it treats missing scope as Tasks unavailable without stopping Calendar sync.
4. Verify holdsTasks/readOnly/hidden/syncDisabled across Google, Microsoft, CalDAV, iCloud, and local providers. Only expose providers/lists that truly support writes.
5. Verify two TaskList widget instances can target different account/list pairs without touching global defaultTaskCalendarId.
6. Verify tasks.list with calendarId only returns the chosen list.
7. Test concurrent modifications made from Dux Calendar and another synced device.
8. Test Dux Calendar disconnect/restart, provider reauth, and operation error rollback.

## 11. References

### Dux Calendar source
- Google task list/task provider: https://github.com/duxlabs-dev/dux-calendar/blob/4a919fb9d3242d3c5ef61dcfc18b74483322591e/core/internal/providers/google/task.go
- Google provider and optional Tasks scope behavior: https://github.com/duxlabs-dev/dux-calendar/blob/4a919fb9d3242d3c5ef61dcfc18b74483322591e/core/internal/providers/google/provider.go
- Task IPC CRUD and calendarId routing: https://github.com/duxlabs-dev/dux-calendar/blob/4a919fb9d3242d3c5ef61dcfc18b74483322591e/core/internal/ipc/tasks.go
- Account/calendar metadata: https://github.com/duxlabs-dev/dux-calendar/blob/4a919fb9d3242d3c5ef61dcfc18b74483322591e/core/internal/ipc/handlers.go
- Dux Calendar overview and keyring storage statement: https://github.com/duxlabs-dev/dux-calendar/blob/master/README.md

### DMS / Quickshell source
- CalendarDankBackend: https://github.com/duxlabs-dev/dux-shell/blob/f5434492729601daa7e5cdc2d0734d8204dfddbb/quickshell/Services/CalendarDankBackend.qml
- CalendarService global default-task behavior: https://github.com/duxlabs-dev/dux-shell/blob/f5434492729601daa7e5cdc2d0734d8204dfddbb/quickshell/Services/CalendarService.qml
- PluginSettings: https://github.com/duxlabs-dev/dux-shell/blob/f5434492729601daa7e5cdc2d0734d8204dfddbb/quickshell/Modules/Plugins/PluginSettings.qml
- SelectionSetting: https://github.com/duxlabs-dev/dux-shell/blob/f5434492729601daa7e5cdc2d0734d8204dfddbb/quickshell/Modules/Plugins/SelectionSetting.qml
- CalendarOverviewCard task-row reference: https://github.com/duxlabs-dev/dux-shell/blob/f5434492729601daa7e5cdc2d0734d8204dfddbb/quickshell/Modules/DDash/Overview/CalendarOverviewCard.qml

### Official Google APIs
- Keep API overview: https://developers.google.com/workspace/keep/api/guides
- Keep notes resource and method list: https://developers.google.com/workspace/keep/api/reference/rest/v1/notes
- Keep list-note creation example: https://developers.google.com/workspace/keep/api/guides/create-notes
- Google Tasks authorization scopes: https://developers.google.com/workspace/tasks/auth
- Google Tasks tasklists.list: https://developers.google.com/workspace/tasks/reference/rest/v1/tasklists/list
- Google Tasks tasks.list: https://developers.google.com/workspace/tasks/reference/rest/v1/tasks/list
- Google Tasks task insert: https://developers.google.com/workspace/tasks/reference/rest/v1/tasks/insert

## 12. v0.1.0 implementation snapshot

The first implementation now exists in this directory:

- TaskListDesktopWidget.qml: desktop card, inherited WindowBlur, explicit-list tasks.list request, a visible Add button plus Enter-key submission, and completion/reopen action.
- TaskListDesktopSettings.qml: per-instance Account and Task list dropdowns plus opacity/radius sliders.
- plugin.json: desktop plugin manifest and settings permissions.

The settings dropdown currently derives task-capable account/list choices from CalendarService.calendars. This avoids adding another discovery socket from the settings view, but means DMS Settings → Time → Calendar must use the Dux Calendar backend (dankcal or auto) when editing widget settings. The widget itself creates one CalendarDankBackend instance for its task operations and always passes the chosen calendarId explicitly. This creates an additional IPC connection/subscription alongside CalendarService's backend; live runtime overhead and reconnect behavior remain to be measured.

Defaults: cardOpacity 80%, cardCornerRadius 28 px. WindowBlur targets root.QsWindow.window and follows BlurService.enabled; compositor strength remains global. The root opts into `acceptsKeyboardFocus` so DMS gives the desktop PanelWindow on-demand keyboard focus for task entry. The header remains a plain row with a small outer side margin (no extra header card/background), and the content top margin is slightly larger. Backend errors remain visible through automatic list reloads; only a new user action or manual refresh clears them. Google `deferredRetry` errors are rendered with cooldown and duplicate-safe refresh guidance: Dux Calendar deliberately does not automatically replay mutations because create retries can create duplicate tasks. The task-row checkbox calls CalendarDankBackend.completeTask() and supports both marking done and reopening.

The v0.1.0 base was installed and discovered by DMS. The user subsequently verified Add and mark done/undone from the live widget after the Google OAuth client was corrected. A six-task list exposed that the unbounded row column needed its own scroll viewport, which led to the v0.2.0 UI work below.

## 13. v0.2.0 UI implementation snapshot

- `DFlickable` wraps task rows with `contentHeight: taskRows.implicitHeight`, a bounded vertical viewport sized to the remaining widget area, and the DMS scrollbar enabled.
- The header keeps the plain text layout and margin. Refresh remains on the right and a new accent-colored rounded-square `+` action sits beside it; it uses `Theme.primary`, `Theme.cornerRadiusS`, a larger `DIcon`, and DMS `StateLayer`. Title/account spacing is tightened. The action opens/closes the inline task form.
- The same form handles Add and Edit. Edit pre-fills the task title and uses `CalendarDankBackend.updateTask(id, {summary})`; Add uses `createTask({calendarId, summary})`.
- Task rows retain completion on the left and place Edit/Delete controls on the right. Delete first exposes an inline confirmation state with Confirm and Cancel actions; only Confirm calls `deleteTask(id)`.
- Every list reload remains filtered to the selected `calendarId`. Update/Delete operate only on task IDs supplied by that filtered list. No global default list or local Planner fallback is used.
- Incomplete tasks sort before completed tasks. Completion updates the widget model optimistically so the row moves to the bottom immediately; completed rows/titles are muted grey. A failed backend completion reloads the authoritative list and restores the server state.
- Existing card opacity/radius defaults, inherited WindowBlur, keyboard-focus opt-in, persistent errors, and duplicate-safe Google deferred-retry guidance remain intact.

The v0.2.0 contract suite checks the manifest, scroll viewport, Add/Edit/Delete/complete operations, confirmation state, explicit-list filtering, and prior blur/account settings. The user asked for a smaller rounded-square plus control and completed-task sorting; both were applied before v0.3.0 work.

## 14. v0.3.0 drag reorder and persistence scope

- A drag handle (`drag_indicator`) is placed to the left of the completion checkbox. Dragging a row vertically swaps it across neighboring rows when it passes their midpoint.
- Dragging is constrained to the same completion group. Incomplete tasks remain above completed tasks; users can reorder within either group.
- The widget stores ordered task IDs in `pluginData.taskOrderByCalendar`, keyed by the selected Dux Calendar calendarId. `DesktopPluginComponent.setData()` persists this to the current desktop widget instance, so separate widget instances and separate task lists retain independent order.
- After drag, the widget updates its displayed list immediately and saves the order locally. Subsequent `tasks.list` refreshes reapply that order; newly added tasks without a saved rank append within their completion group.
- **This is widget-local ordering, not provider/cloud ordering.** The installed Dux Calendar 2.1.3 IPC method catalog exposes tasks list/get/create/update/complete/delete but not `tasks.move`, and its Google provider does not call `Tasks.Move`. Google Tasks API itself supports `POST .../tasks/{task}/move` with a `previous` task ID. Cloud-synced ordering would therefore require adding an explicit `tasks.move` IPC method and provider interface to Dux Calendar before the widget can request it. References: https://developers.google.com/workspace/tasks/reference/rest/v1/tasks/move and https://developers.google.com/workspace/tasks/order.
- The rounded-square + surface is 34×34 px with the larger plus glyph retained. Success messages (Add/Edit/Delete/Order saved) clear after three seconds; pending messages remain until their backend callback, and errors are not auto-dismissed.
