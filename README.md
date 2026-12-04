# DuxPlugins

Manually installable desktop widgets for Dux Modular Shell (DMS).

## Media Player Desktop Widget

The widget hosts DMS's **installed** `MediaPlayerTab` component directly. It does not bundle or copy the Dashboard media presentation QML. MPRIS playback, Bento/Material layout, artwork, lyrics, controls, accent colours, and Dashboard media options therefore come from the installed DMS version and follow its runtime updates.

**Requirements:** DMS `>=2.2.0`. The local machine used while preparing this plugin reports `dms (git) v2.2-5958`.

**Plugin version:** `0.3.2`.

### Manual installation

Run the commands from the **repository root** (`~/workspace/DuxPlugins`), not from inside `MediaPlayer-Widget/`:

```fish
cd ~/workspace/DuxPlugins
mkdir -p "$HOME/.config/dms/plugins/MediaPlayer-Widget"
rm -rf "$HOME/.config/dms/plugins/MediaPlayer-Widget/Media" \
  "$HOME/.config/dms/plugins/MediaPlayer-Widget/MediaPlayerDesktopTab.qml" \
  "$HOME/.config/dms/plugins/MediaPlayer-Widget/THIRD_PARTY_NOTICES.md"
cp -a MediaPlayer-Widget/. "$HOME/.config/dms/plugins/MediaPlayer-Widget/"
dms restart
```

The widget is desktop-only. After DMS restarts, enter desktop widget edit mode, open the desktop widget library, and add **Media Player Desktop Widget**.

The removal step above cleans up the old bundled v0.2.0 media snapshot. For future updates, the `rm -rf` step is not needed; run only the `cp -a` command and restart DMS. The source path ends in `/.` deliberately: it copies the **contents** of `MediaPlayer-Widget` into the DMS plugin directory, instead of creating a nested `MediaPlayer-Widget/MediaPlayer-Widget/` directory. Do not copy the source folder into the repository itself. Only the small plugin wrapper and settings component are installed; the actual player UI is loaded dynamically from DMS.

### Card settings

Open this widget's settings from desktop widget edit mode. The settings are stored per widget instance.

- **Card opacity:** 0–100%. This changes only the background rectangle, not the opacity of the player, text, controls, artwork, or lyrics.
- **Card corner radius:** 0–48 px.

The card uses `Theme.hostSurface`, so its colour follows the current DMS desktop/interface theme. Its opacity and radius are local to this widget instance.

### Required DMS transparency mode

The installed DMS `MediaPlayerTab` owns its own Bento/Material surface. DMS intentionally makes those foreground surfaces fully transparent when background blur is enabled and **Foreground layers** is disabled. That lets this plugin's card show behind the player while all player content stays at full opacity.

The widget registers its own `WindowBlur` region against the containing Quickshell `QsWindow` (`root.QsWindow.window`). It follows the global DMS blur enable/strength settings (`BlurService.enabled` / `SettingsData.blurStrength`) just like DMS bars. Turn on background blur in DMS Settings. Turn off **Foreground layers** under **DMS Settings → Theme → Surfaces** if the installed Bento/Material foreground surface is covering the card.

The plugin does not change global DMS settings itself. Blur strength remains global; the widget only registers its region and matching card radius. With foreground layers enabled, DMS may draw its normal opaque media surface over the card.

There is no separate per-widget blur-strength slider: DMS exposes compositor blur strength globally, and this widget inherits that value. The existing Card opacity slider controls card tint/transparency, not compositor blur strength.

### Shared behavior

- **Player style:** Bento/Material follows Dashboard > Media > Player style.
- **Accent:** follows the active DMS/Dashboard media accent setting, including Album Art Accent when enabled there.
- **Playback:** previous, play/pause, next, seek, volume, and player selection use the installed DMS MPRIS and audio services.
- **Lyrics:** lyrics availability, providers, and smooth-lyrics behavior use the installed DMS lyrics service and Dashboard media settings.
- **Artwork:** album artwork remains inside the player. The Dashboard album-art backdrop is disabled for this desktop instance so it does not replace the desktop card.
- **Empty state:** when no MPRIS player is active, the installed Dashboard media tab provides its normal empty state.

Because the player UI is imported from the installed DMS module, updates to Bento/Material presentation and media controls follow DMS upgrades without maintaining a local snapshot.

### Runtime verification

After manual installation, verify:

1. The widget appears in the desktop widget library and can be added.
2. Change the global DMS blur setting/strength and confirm the widget follows it like the bar. With Foreground layers disabled, confirm the card is visible behind the player.
3. Card opacity changes from 0%, 50%, 80%, to 100% without fading controls or text.
4. Card corner radius changes from 0 to 48 px and updates the background.
5. Dashboard Player style changes between Bento and Material and the desktop widget follows.
6. Dashboard Album Art Accent changes are reflected in the desktop player.
7. Previous, play/pause, next, seek, volume, and player selection work.
8. Lyrics and the empty-player state behave as they do in Dashboard.
9. Resize, edit, hide, remove, and re-add the widget without stale UI state.

### Known verification boundary

The Python contract tests validate the plugin manifest, settings component, direct import of the installed DMS media tab, and the global `WindowBlur` region wiring. No standalone `qmllint` is available on the workstation, so actual plugin loading and visual behavior must be checked in the running DMS session after manual installation.

## Calendar Desktop Widget

The Calendar widget hosts the installed Dashboard `CalendarOverviewCard`, `CalendarEventDetail`, and `CalendarEventEditor`; it does not copy the Dashboard calendar source. Month navigation, event markers, event editing, task behavior, backend selection, and locale therefore follow the installed DMS implementation. It adds per-widget Card opacity (0–100%) and corner radius (0–48 px). It also registers a `WindowBlur` region against the containing Quickshell `QsWindow`, so global DMS blur settings apply to the widget. Current plugin version: `0.1.3`.

The Calendar widget inherits global DMS blur strength; there is no separate per-widget blur-strength slider because the compositor setting is global.

### Manual installation

Run from the **repository root** (`~/workspace/DuxPlugins`), not from inside `Calendar-Widget/`:

```fish
cd ~/workspace/DuxPlugins
mkdir -p "$HOME/.config/dms/plugins/Calendar-Widget"
cp -a Calendar-Widget/. "$HOME/.config/dms/plugins/Calendar-Widget/"
dms restart
```

After restart, add **Calendar Desktop Widget** from the desktop widget library. For details and runtime checks, see `Calendar-Widget/README.md` from the repository root.

The `Calendar-Widget/.` source path copies the directory's **contents** into DMS's plugin directory. Do not use `cp -a Calendar-Widget/ .../Calendar-Widget/` when that destination already exists: that copies the directory itself and creates an unwanted nested `Calendar-Widget/Calendar-Widget/`.

## Task List Desktop Widget

The Task List widget (v0.3.0) lists tasks from one Dux Calendar task list selected per widget instance. It supports a scrollable list, rounded-square accent + trigger, Add/Edit form, per-row Edit/Delete actions (Delete requires confirmation), mark done/undone, and drag reorder saved per widget instance. Completed tasks move to the bottom and use muted styling. Manual order is local to this widget and does not change Google Tasks / Dux Calendar ordering. The selected account and task list are configured in the widget settings; it does not use DMS's global default task list or local Planner JSON fallback. It inherits global DMS blur and has per-instance Card opacity (default 80%) and corner radius (default 28 px).

Requirements: Dux Calendar must be installed/running with a writable task-capable account/list. DMS Settings → Time → Calendar should use the Dux Calendar backend (`dankcal` or `auto`) so the account/task-list metadata is available to widget settings. For Google accounts, the connected Dux Calendar account needs the Google Tasks API scope.

Install from the repository root (`~/workspace/DuxPlugins`):

```fish
cd ~/workspace/DuxPlugins
mkdir -p "$HOME/.config/dms/plugins/TaskList-Widget"
cp -a TaskList-Widget/. "$HOME/.config/dms/plugins/TaskList-Widget/"
dms restart
```

After restart, open desktop widget edit mode, add **Task List Desktop Widget**, and select the Account and Task list in its settings.
