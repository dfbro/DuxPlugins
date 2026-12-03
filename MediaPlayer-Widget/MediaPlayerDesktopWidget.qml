import QtQuick
import qs.Common
import qs.Modules.Plugins
import qs.Modules.DDash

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

    // Background only: do not apply opacity to the player, its text, controls, or lyrics.
    // DMS's Bento/Material surfaces reveal this card when blur is active and Foreground Layers is off.
    Rectangle {
        anchors.fill: parent
        z: 0
        radius: root.cardCornerRadius
        color: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)
    }

    MediaPlayerTab {
        anchors.fill: parent
        z: 1
        enabled: !root.editMode
        // Keep album artwork in the player, but do not use it as the desktop surface backdrop.
        wallpaperEnabled: false
    }
}
