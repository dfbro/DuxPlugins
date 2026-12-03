import QtQuick
import qs.Common
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "desktopMediaPlayer"

    SliderSetting {
        settingKey: "cardOpacity"
        label: "Card opacity"
        description: "Changes only the background card. Player controls and content stay fully opaque."
        defaultValue: 80
        minimum: 0
        maximum: 100
        unit: "%"
    }

    SliderSetting {
        settingKey: "cardCornerRadius"
        label: "Card corner radius"
        description: "Corner radius of the desktop background card."
        defaultValue: 28
        minimum: 0
        maximum: 48
        unit: "px"
    }
}
