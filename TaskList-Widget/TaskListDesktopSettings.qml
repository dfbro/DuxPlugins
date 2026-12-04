import QtQuick
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.DCommon.Widgets
import qs.Widgets

PluginSettings {
    id: root

    pluginId: "desktopTaskList"

    Column {
        id: selectionSettings
        width: parent.width
        spacing: Theme.spacingM

        property string selectedAccountId: ""
        property string selectedTaskCalendarId: ""

        readonly property var taskCalendars: (CalendarService.calendars || [])
            .filter(calendar => calendar.holdsTasks
                && !calendar.readOnly
                && !calendar.hidden
                && !calendar.syncDisabled
                && !!calendar.accountId)

        readonly property var accountOptions: {
            const byId = {};
            for (const calendar of taskCalendars) {
                if (byId[calendar.accountId])
                    continue;
                byId[calendar.accountId] = {
                    "id": calendar.accountId,
                    "name": calendar.accountName || calendar.accountId,
                    "kind": calendar.accountKind || "account",
                    "label": (calendar.accountName || calendar.accountId)
                        + " · " + (calendar.accountKind || "account")
                        + " (" + calendar.accountId.slice(-4) + ")"
                };
            }
            return Object.values(byId).sort((a, b) => a.name.localeCompare(b.name));
        }

        readonly property var selectedAccount: accountOptions.find(account => account.id === selectedAccountId) ?? null

        readonly property var taskListOptions: taskCalendars
            .filter(calendar => calendar.accountId === selectedAccountId)
            .map(calendar => ({
                "id": calendar.id,
                "name": calendar.name,
                "label": calendar.name + " · " + calendar.id.slice(-4)
            }))
            .sort((a, b) => a.name.localeCompare(b.name))

        function loadValue() {
            selectedAccountId = root.loadValue("taskAccountId", "");
            selectedTaskCalendarId = root.loadValue("taskCalendarId", "");
        }

        function saveAccount(value) {
            if (value === selectedAccountId)
                return;
            selectedAccountId = value;
            selectedTaskCalendarId = "";
            root.saveValue("taskAccountId", selectedAccountId);
            root.saveValue("taskCalendarId", "");
        }

        function saveTaskList(value) {
            selectedTaskCalendarId = value;
            root.saveValue("taskCalendarId", selectedTaskCalendarId);
        }

        StyledText {
            width: parent.width
            text: "Choose which Dux Calendar account and task list this widget uses. This selection is saved per widget instance."
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.onSurfaceVariant
            wrapMode: Text.WordWrap
        }

        StyledText {
            width: parent.width
            visible: !CalendarService.dankConnected
            text: CalendarService.dankBinaryExists
                ? "Dux Calendar is not connected. Start it and reopen these settings."
                : "Dux Calendar is not installed or unavailable."
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.error
            wrapMode: Text.WordWrap
        }

        DDropdown {
            width: parent.width
            text: "Account"
            description: "Connected accounts with writable task lists"
            options: selectionSettings.accountOptions.map(account => account.label)
            currentValue: {
                const account = selectionSettings.selectedAccount;
                return account ? account.label : "";
            }
            enabled: selectionSettings.accountOptions.length > 0
            onValueChanged: value => {
                const selected = selectionSettings.accountOptions.find(account => account.label === value);
                if (selected)
                    selectionSettings.saveAccount(selected.id);
            }
        }

        DDropdown {
            width: parent.width
            text: "Task list"
            description: "Tasks are written only to this selected list"
            options: selectionSettings.taskListOptions.map(calendar => calendar.label)
            currentValue: {
                const calendar = selectionSettings.taskListOptions.find(item => item.id === selectionSettings.selectedTaskCalendarId);
                return calendar ? calendar.label : "";
            }
            enabled: selectionSettings.selectedAccountId !== "" && selectionSettings.taskListOptions.length > 0
            onValueChanged: value => {
                const selected = selectionSettings.taskListOptions.find(calendar => calendar.label === value);
                if (selected)
                    selectionSettings.saveTaskList(selected.id);
            }
        }

        StyledText {
            width: parent.width
            visible: CalendarService.dankConnected && selectionSettings.accountOptions.length === 0
            text: "No writable Dux Calendar task lists were found. Check that an account has a task-capable calendar or Google Tasks list."
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.onSurfaceVariant
            wrapMode: Text.WordWrap
        }
    }

    SliderSetting {
        settingKey: "cardOpacity"
        label: "Card opacity"
        description: "Changes only the background card. Task text and controls remain fully opaque."
        defaultValue: 80
        minimum: 0
        maximum: 100
        unit: "%"
    }

    SliderSetting {
        settingKey: "cardCornerRadius"
        label: "Card corner radius"
        description: "Corner radius of the desktop card and blur region."
        defaultValue: 28
        minimum: 0
        maximum: 48
        unit: "px"
    }
}
