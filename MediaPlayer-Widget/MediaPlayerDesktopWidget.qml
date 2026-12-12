import QtQuick
import Quickshell
import qs.Common
import qs.Modules.Plugins
import qs.Modules.DDash
import qs.Modules.DDash.Media
import qs.Services
import qs.Widgets

DesktopPluginComponent {
    id: root

    minWidth: 480
    minHeight: 280
    clip: true

    // Injected by the desktop widget host while this instance is being positioned.
    property bool editMode: false

    readonly property real cardOpacity: {
        const value = Number(pluginData.cardOpacity ?? 80);
        return Math.max(0, Math.min(100, Number.isFinite(value) ? value : 80)) / 100;
    }

    readonly property real cardCornerRadius: {
        const value = Number(pluginData.cardCornerRadius ?? Theme.cornerRadiusXL);
        return Math.max(0, Math.min(48, Number.isFinite(value) ? value : Theme.cornerRadiusXL));
    }

    // Keep typography, artwork and seekbar preferences from the Media dashboard, but
    // instantiate MaterialChrome directly so dashboard style selection cannot choose Bento.
    readonly property var options: DashRegistry.resolvedOptions("media") ?? ({})
    readonly property var activePlayer: MprisController.activePlayer
    readonly property real stableLength: MprisController.activePlayerStableLength
    readonly property var allPlayers: MprisController.availablePlayers
    property bool live: Window.window?.visible ?? false
    property bool audioRefHeld: false
    readonly property var presentation: mediaPresentation.current
    readonly property bool idle: !presentation
    property bool wallpaperEnabled: false
    property string panel: ""
    property Item panelOpener: null
    property bool isSeeking: false
    property real previousVolume: 0
    property bool lyricsOpen: false
    property bool lyricsRestoring: false
    property Item lyricsFocusTarget: null
    property Item lyricsOpener: null
    property Item lyricsSourceButton: null

    readonly property bool lyricsEnabled: (options?.lyrics ?? MediaOptions.defaults.lyrics)
        && DMSService.capabilities.includes("lyrics")
    readonly property bool smoothLyrics: options?.smoothLyrics ?? MediaOptions.defaults.smoothLyrics
    readonly property color accent: MediaAccentService.accent

    readonly property bool __isChromeBrowser: {
        if (!activePlayer?.identity)
            return false;
        const identity = activePlayer.identity.toLowerCase();
        return identity.includes("chrome") || identity.includes("chromium");
    }
    readonly property bool volumeAvailable: !!((activePlayer && activePlayer.volumeSupported && !__isChromeBrowser)
        || (AudioService.sink && AudioService.sink.audio))
    readonly property bool usePlayerVolume: !!(activePlayer && activePlayer.volumeSupported && !__isChromeBrowser)
    readonly property real reportedVolume: usePlayerVolume ? activePlayer.volume : AudioService.getNodeVolume(AudioService.sink)
    property real pendingVolume: -1
    readonly property real currentVolume: pendingVolume >= 0 ? pendingVolume : reportedVolume
    readonly property real maxVolumePercent: usePlayerVolume ? 100 : AudioService.sinkMaxVolume

    readonly property Item focusTarget: mediaChrome.item?.focusTarget ?? null
    readonly property Item previousFocusTarget: mediaChrome.item?.previousFocusTarget ?? null

    readonly property point windowPosition: root.QsWindow.window
        ? root.QsWindow.window.itemPosition(root)
        : Qt.point(0, 0)

    implicitHeight: mediaChrome.item?.implicitHeight ?? DashMetrics.tabMinHeight

    onReportedVolumeChanged: {
        if (pendingVolume >= 0 && Math.abs(reportedVolume - pendingVolume) < 0.005)
            clearPendingVolume();
    }
    onUsePlayerVolumeChanged: clearPendingVolume()
    onActivePlayerChanged: clearPendingVolume()
    onIdleChanged: {
        if (!idle)
            return;
        panel = "";
        isSeeking = false;
    }
    onLyricsEnabledChanged: {
        if (lyricsEnabled) {
            restoreLyrics();
            return;
        }
        lyricsOpen = false;
    }
    onLyricsOpenChanged: {
        if (lyricsOpen)
            return;
        lyricsFocusTimer.restart();
        if (panel === "lyrics")
            panel = "";
    }

    Timer {
        id: lyricsFocusTimer
        interval: 0
        onTriggered: {
            if (!root.live || !root.lyricsOpener?.visible || !root.lyricsOpener.enabled)
                return;
            if (typeof root.lyricsOpener.requestFocus === "function") {
                root.lyricsOpener.requestFocus(false, Qt.OtherFocusReason);
                return;
            }
            root.lyricsOpener.forceActiveFocus(Qt.OtherFocusReason);
        }
    }

    Timer {
        id: pendingVolumeTimer
        interval: DashMetrics.mediaVolumeEchoTimeout
        onTriggered: root.pendingVolume = -1
    }

    MediaPresentation {
        id: mediaPresentation
        player: root
    }

    Component.onCompleted: syncAudioRef(live)
    Component.onDestruction: syncAudioRef(false)

    onLiveChanged: {
        syncAudioRef(live);
        if (live) {
            restoreLyrics();
            return;
        }
        panel = "";
        if (!(Window.window?.visible ?? false))
            lyricsOpen = false;
    }

    function syncAudioRef(wanted) {
        if (wanted === audioRefHeld)
            return;
        audioRefHeld = wanted;
        if (wanted) {
            AudioService.addRef();
            return;
        }
        AudioService.removeRef();
    }

    function cycleFocus(backwards) {
        return mediaChrome.item?.cycleFocus(backwards) ?? false;
    }

    function selectablePlayers() {
        return (allPlayers || []).filter(player => player && (player === activePlayer || !MprisController.isIdle(player)));
    }

    function outputStatus(node) {
        if (node !== AudioService.sink)
            return I18n.tr("Available");
        if (node?.audio?.muted)
            return I18n.tr("Muted");
        return presentation?.playing ? I18n.tr("Playing", "Audio output currently playing media") : I18n.tr("Active");
    }

    function togglePanel(panelId, opener) {
        panelOpener = opener ?? null;
        panel = panel === panelId ? "" : panelId;
    }

    function showPanel(panelId) {
        panel = panelId;
    }

    function restoreLyrics() {
        if (!live || !lyricsEnabled || !CacheData.mediaLyricsOpen)
            return;
        lyricsRestoring = true;
        lyricsOpen = true;
        lyricsRestoring = false;
    }

    function ownsFocus() {
        for (let item = Window.activeFocusItem; item; item = item.parent) {
            if (item === root)
                return true;
        }
        return false;
    }

    function toggleLyrics(opener) {
        if (!lyricsEnabled)
            return;
        lyricsOpener = opener ?? null;
        lyricsOpen = !lyricsOpen;
        CacheData.set("mediaLyricsOpen", lyricsOpen);
        lyricsFocusTimer.stop();
    }

    function getVolumeIcon() {
        if (!volumeAvailable)
            return "volume_off";
        if (usePlayerVolume)
            return currentVolume === 0 ? "music_off" : "music_note";
        return AudioService.sinkVolumeIconName;
    }

    function clearPendingVolume() {
        pendingVolume = -1;
        pendingVolumeTimer.stop();
    }

    function setVolume(ratio) {
        if (!volumeAvailable)
            return;
        const clamped = Math.min(maxVolumePercent / 100, Math.max(0, ratio));
        SessionData.suppressOSDTemporarily();
        if (usePlayerVolume) {
            pendingVolume = clamped;
            pendingVolumeTimer.restart();
            activePlayer.volume = clamped;
            return;
        }
        const audio = AudioService.sink?.audio;
        if (!audio)
            return;
        AudioService.setNodeVolume(AudioService.sink, clamped);
        if (clamped > 0)
            audio.muted = false;
    }

    function adjustVolume(step) {
        setVolume((Math.round(currentVolume * 100) + step) / 100);
    }

    function toggleMute() {
        if (!volumeAvailable)
            return;
        if (!usePlayerVolume) {
            SessionData.suppressOSDTemporarily();
            AudioService.sink.audio.muted = !AudioService.sink.audio.muted;
            return;
        }
        if (currentVolume > 0) {
            previousVolume = currentVolume;
            setVolume(0);
            return;
        }
        setVolume(previousVolume > 0 ? previousVolume : 0.5);
    }

    // Desktop plugins run in their own transparent PanelWindow. Register this
    // window region so the compositor applies the same global blur as DMS bars.
    WindowBlur {
        targetWindow: root.QsWindow.window
        blurEnabled: BlurService.enabled
        surfaceColor: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)
        blurX: root.windowPosition.x
        blurY: root.windowPosition.y
        blurWidth: root.width
        blurHeight: root.height
        blurRadius: root.cardCornerRadius
    }

    // MaterialChrome owns its own surface while a track is available. Keep the same
    // theme-aware card surface when its Loader is inactive in the idle state.
    Rectangle {
        id: idleBackground
        anchors.fill: parent
        visible: root.idle
        z: 0
        radius: root.cardCornerRadius
        color: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)
        border.width: Theme.layerOutlineWidth
        border.color: Theme.outlineMedium
    }

    Component {
        id: materialChrome

        MaterialChrome {
            player: root
            surfaceColor: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)
            backdropRadius: root.cardCornerRadius
        }
    }

    Loader {
        id: mediaChrome
        anchors.fill: parent
        active: !root.idle
        enabled: !root.editMode
        z: 1
        sourceComponent: materialChrome
    }

    Loader {
        anchors.fill: parent
        active: root.idle
        sourceComponent: MediaEmptyState {}
    }
}
