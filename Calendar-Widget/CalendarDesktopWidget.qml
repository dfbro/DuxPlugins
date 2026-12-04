import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.Modules.DDash.Overview
import qs.Widgets

DesktopPluginComponent {
    id: root

    minWidth: 420
    minHeight: 360
    clip: true

    // Provided by DesktopPluginWrapper.
    property bool editMode: false

    property string overlayMode: ""
    property var selectedEvent: null
    property date editorInitialDate: new Date()

    readonly property real cardOpacity: {
        const value = Number(pluginData.cardOpacity ?? 80);
        return Math.max(0, Math.min(100, Number.isFinite(value) ? value : 80)) / 100;
    }

    readonly property real cardCornerRadius: {
        const value = Number(pluginData.cardCornerRadius ?? Theme.cornerRadiusXL);
        return Math.max(0, Math.min(48, Number.isFinite(value) ? value : Theme.cornerRadiusXL));
    }
    readonly property point windowPosition: root.QsWindow.window
        ? root.QsWindow.window.itemPosition(root)
        : Qt.point(0, 0)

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

    readonly property bool canEditSelectedEvent: CalendarService.canCreateEvents
        && !!selectedEvent
        && !selectedEvent.readOnly
        && !(selectedEvent.id && selectedEvent.id.startsWith("task_"))

    function showDetail(eventData) {
        selectedEvent = eventData;
        overlayMode = "detail";
    }

    function showEditor(eventData, initialDate) {
        selectedEvent = eventData ?? null;
        editorInitialDate = initialDate ?? new Date();
        overlayMode = "editor";
    }

    function dismissOverlay() {
        overlayMode = "";
        selectedEvent = null;
    }

    onEditModeChanged: {
        if (editMode)
            dismissOverlay();
    }

    function deleteSelectedEvent() {
        const eventId = selectedEvent?.id;
        if (eventId)
            CalendarService.deleteEvent(eventId, null);
        dismissOverlay();
    }

    // Only the card background receives alpha; the installed CalendarOverviewCard remains opaque.
    Rectangle {
        anchors.fill: parent
        z: 0
        radius: root.cardCornerRadius
        color: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)
    }

    CalendarOverviewCard {
        id: calendarCard

        anchors.fill: parent
        z: 1
        enabled: !root.editMode && root.overlayMode === ""
        color: "transparent"
        restRadius: root.cardCornerRadius
        clipContent: true

        onDetailRequested: eventData => root.showDetail(eventData)
        onEditorRequested: (eventData, initialDate) => root.showEditor(eventData, initialDate)
    }

    Rectangle {
        anchors.fill: parent
        z: 2
        visible: root.overlayMode !== ""
        radius: root.cardCornerRadius
        color: Theme.withAlpha(Theme.backdropColor, Theme.scrimAlpha)

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: root.dismissOverlay()
        }
    }

    Rectangle {
        id: overlayPanel

        anchors.fill: parent
        anchors.margins: Theme.spacingM
        z: 3
        visible: root.overlayMode !== ""
        radius: Theme.cornerRadiusL
        color: Theme.cardSurface
        border.width: Theme.layerOutlineWidth
        border.color: Theme.outlineMedium
        clip: true

        Column {
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingS

            StyledText {
                width: parent.width
                height: Theme.buttonHeightS
                text: root.overlayMode === "detail"
                    ? (root.selectedEvent?.title ?? I18n.tr("Event details"))
                    : (root.selectedEvent ? I18n.tr("Edit event") : I18n.tr("New event"))
                font.pixelSize: Theme.fontSizeLarge
                font.weight: Theme.fontWeightMedium
                color: Theme.surfaceText
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight
            }

            Flickable {
                width: parent.width
                height: parent.height - Theme.buttonHeightS - parent.spacing
                clip: true
                contentWidth: width
                contentHeight: overlayLoader.height
                boundsBehavior: Flickable.StopAtBounds

                Loader {
                    id: overlayLoader

                    width: parent.width
                    height: item?.implicitHeight ?? 0
                    active: root.overlayMode !== ""
                    sourceComponent: root.overlayMode === "detail" ? detailComponent : editorComponent
                }
            }
        }
    }

    Component {
        id: detailComponent

        CalendarEventDetail {
            width: overlayLoader.width
            eventData: root.selectedEvent
            canEdit: root.canEditSelectedEvent

            onEditRequested: root.showEditor(root.selectedEvent, root.selectedEvent?.start ?? new Date())
            onDeleteRequested: root.deleteSelectedEvent()
            onCloseRequested: root.dismissOverlay()
        }
    }

    Component {
        id: editorComponent

        CalendarEventEditor {
            width: overlayLoader.width
            eventData: root.selectedEvent
            initialDate: root.editorInitialDate

            onSaved: root.dismissOverlay()
            onCloseRequested: root.dismissOverlay()
        }
    }

    Keys.onEscapePressed: {
        if (root.overlayMode !== "")
            root.dismissOverlay();
    }
}
