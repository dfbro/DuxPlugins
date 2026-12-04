# Task List Desktop Widget

**Plugin version:** 0.3.0.
**Status:** scrollable task list with widget-local drag reorder; runtime verification required.

A DMS desktop task list backed by a selected Dux Calendar task-capable calendar. The widget stores the selected account and task-list IDs per widget instance and limits every task view to that exact list.

## Requirements

- DMS >= 2.2.0.
- Dux Calendar installed and running, with at least one connected account that exposes a writable task list.
- DMS Settings → Time → Calendar should use the Dux Calendar backend (dankcal or auto); the edit-settings dropdown reads the task-capable accounts/lists exposed by CalendarService.
- For Google accounts, Dux Calendar must have the Google Tasks API scope. Older accounts may need reauthorization from Dux Calendar if the Tasks scope was added after account setup.

## Features

- Per-instance Account and Task list dropdowns in widget edit settings.
- Task list filtered to the selected account; the selected task-list ID is the target of task CRUD.
- Scrollable task list with a visible scrollbar when the list exceeds the widget viewport.
- Rounded-square accent `+` button with a larger glyph beside Refresh opens the in-widget Add form.
- Add and edit task titles in the same form; Enter or Save submits the form.
- Edit and Delete actions are aligned on the right of each task row.
- Delete requires a second confirmation action and can be cancelled.
- Mark tasks done/undone through Dux Calendar IPC.
- Completed tasks move to the bottom immediately and use muted grey row/title styling; failed updates reload the authoritative state.
- Drag the handle at the left of a row to reorder tasks. The order is saved per widget instance and survives refresh/restart.
- Manual drag order is widget-local only. It does not change the task order in Google Tasks or Dux Calendar because the installed Dux Calendar IPC currently does not expose the provider's move operation.
- The rounded-square `+` surface is 34×34 px. Success messages (Added/Updated/Deleted/Order saved) clear after about three seconds; pending messages stay until the backend responds, and errors remain visible.
- Form content is only cleared after the backend confirms success.
- The header stays on the card surface and has a small outer side margin; submission shows a status message or the backend error.
- The widget opts into DMS on-demand keyboard focus so the add-task input can receive key events inside its PanelWindow.
- Backend errors remain visible when the task list auto-refreshes; they clear when the user retries or manually refreshes.
- Google quota/transient-server deferred-write errors explain the cooldown and instruct the user to refresh/check for the task before submitting again. Dux Calendar deliberately avoids automatically replaying task-creation requests because a retry can create duplicates.
- Card opacity (default 80%) and corner radius (default 28 px).
- Inherits global DMS blur enablement and compositor strength through WindowBlur / BlurService. The region targets the containing Quickshell QsWindow.
- Task content and controls remain fully opaque; opacity affects only the background card.

The widget never falls back to DMS's global default task calendar or to the local Planner JSON file when its selected cloud task list is unavailable.

## Manual installation

Run from the repository root (~/workspace/DuxPlugins):

```fish
cd ~/workspace/DuxPlugins
mkdir -p "$HOME/.config/dms/plugins/TaskList-Widget"
cp -a TaskList-Widget/. "$HOME/.config/dms/plugins/TaskList-Widget/"
dms restart
```

After restart, open desktop widget edit mode, add Task List Desktop Widget, then open its settings and select an account and task list.

## Current scope

The current implementation covers list, add, edit title, delete with confirmation, done/undone, and per-widget drag reorder. Due-date editing, filters, cloud-synced reorder, and backup snapshots are not implemented yet.

## Backup semantics

Dux Calendar's provider integration syncs the selected task list with its cloud provider (for example, Google Tasks). This is cloud sync, not a versioned backup. A separate export/snapshot feature with retention and restore semantics is a future enhancement.

## Known validation boundary

Static contract tests validate the manifest, settings keys, explicit calendarId task routing, create/update/delete/complete calls, scroll behavior, row actions, and global blur/card defaults. QML runtime loading and visual behavior must be verified in the active DMS session.
