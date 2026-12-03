# Calendar Desktop Widget

A manually installable DMS desktop calendar. The widget hosts the installed DMS Dashboard Calendar card and its event detail/editor components; it does not copy the calendar grid, event UI, or backend source.

**Plugin version:** `0.1.1`.

## Requirements

- DMS `>=2.2.0`.
- Configure a calendar backend under DMS Settings → Time → Calendar. Backend availability and selection are managed by the installed `CalendarService`.

## Manual installation

Run from the workspace root (`~/workspace`):

```sh
mkdir -p ~/.config/dms/plugins/Calendar-Widget
cp -a DuxPlugins/Calendar-Widget/. ~/.config/dms/plugins/Calendar-Widget/
dms restart
```

After restart, open desktop widget edit mode, open the desktop widget library, and add **Calendar Desktop Widget**.

To update later, run the same `cp -a` command and restart DMS.

## Features

- Hosts DMS's existing `CalendarOverviewCard`, so month navigation, Today, selected-day event lists, task completion/reordering, event markers and DMS locale/settings follow the installed Dashboard implementation.
- Hosts the installed `CalendarEventDetail` and `CalendarEventEditor` in a small desktop overlay for opening and editing events.
- Uses the DMS `CalendarService` for calendar backends, event loading, tasks and backend availability.
- Supports per-widget Card opacity and corner radius. Opacity changes only the background rectangle; the Dashboard calendar card remains at full opacity.
- The outer card colour follows `Theme.hostSurface`.

## Card transparency

The installed Dashboard Calendar card uses DMS foreground-layer surfaces for some inner elements. If you want the desktop card to show through those surfaces while using background blur, enable background blur and disable **Foreground layers** under **DMS Settings → Theme → Surfaces**. The plugin does not change this global DMS setting.

## Runtime verification

1. Confirm the widget appears in the desktop widget library after restart.
2. Navigate months, return to Today, and select dates.
3. Confirm event dots and the selected-day event list reflect the configured calendar backend.
4. Open an event, inspect its detail view, and verify edit/delete availability for writable calendars.
5. Create or edit an event on a writable Dux Calendar backend.
6. Complete/reorder tasks and add a task; confirm the installed DMS CalendarService handles it.
7. Test the no-backend and Dux Calendar-not-running states.
8. Change Card opacity and corner radius; confirm they affect only the background.
9. Resize, edit, hide, remove, and re-add the widget.

## Implementation

The desktop widget imports `CalendarOverviewCard`, `CalendarEventDetail`, and `CalendarEventEditor` from `qs.Modules.DDash.Overview`. Calendar backend state, event loading, local/Dux Calendar task behavior, date grid, editing and Dashboard options remain provided by the installed DMS implementation. Only the desktop wrapper, per-instance background card, and overlay host are plugin-owned.
