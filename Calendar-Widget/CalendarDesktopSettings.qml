import QtQuick
import qs.Common
import qs.Modules.Plugins

PluginSettings {
    id: root

    pluginId: "desktopCalendar"

    SliderSetting {
        settingKey: "cardOpacity"
        label: "Card opacity"
        description: "Changes only the calendar card background."
        defaultValue: 80
        minimum: 0
        maximum: 100
        unit: "%"
    }

    SliderSetting {
        settingKey: "cardCornerRadius"
        label: "Card corner radius"
        description: "Corner radius of the calendar widget background."
        defaultValue: 28
        minimum: 0
        maximum: 48
        unit: "px"
    }
}
