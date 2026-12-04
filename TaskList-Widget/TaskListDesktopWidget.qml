import QtQuick
import Quickshell
import qs.Common
import qs.Services
import qs.Modules.Plugins
import qs.DCommon.Widgets
import qs.Widgets

DesktopPluginComponent {
    id: root

    minWidth: 340
    minHeight: 360
    clip: true

    property bool editMode: false
    // DesktopWidgetContent uses this opt-in to give the PanelWindow on-demand
    // keyboard focus. Without it, text inputs can show a caret but receive no keys.
    property bool acceptsKeyboardFocus: true
    property bool loading: false
    property bool savingTask: false
    property string updatingTaskId: ""
    property string editingTaskId: ""
    property string deleteConfirmTaskId: ""
    property string deletingTaskId: ""
    property bool formOpen: false
    property string errorText: ""
    property string statusText: ""
    property var taskItems: []
    property var taskOrder: []

    readonly property real cardOpacity: {
        const value = Number(pluginData.cardOpacity ?? 80);
        return Math.max(0, Math.min(100, Number.isFinite(value) ? value : 80)) / 100;
    }

    readonly property real cardCornerRadius: {
        const value = Number(pluginData.cardCornerRadius ?? 28);
        return Math.max(0, Math.min(48, Number.isFinite(value) ? value : 28));
    }

    readonly property string taskAccountId: String(pluginData.taskAccountId ?? "")
    readonly property string taskCalendarId: String(pluginData.taskCalendarId ?? "")

    readonly property point windowPosition: root.QsWindow.window
        ? root.QsWindow.window.itemPosition(root)
        : Qt.point(0, 0)

    readonly property var selectedCalendar: {
        const items = tasksBackend.calendars || [];
        return items.find(calendar => calendar.id === root.taskCalendarId) ?? null;
    }

    readonly property bool validSelection: !!selectedCalendar
        && selectedCalendar.holdsTasks
        && !selectedCalendar.readOnly
        && !selectedCalendar.hidden
        && !selectedCalendar.syncDisabled
        && selectedCalendar.accountId === root.taskAccountId

    readonly property bool canWrite: tasksBackend.connected && validSelection && !root.editMode

    Timer {
        id: statusTimer
        interval: 3000
        repeat: false
        onTriggered: root.statusText = ""
    }

    function clearStatus() {
        statusTimer.stop();
        statusText = "";
    }

    function showStatus(message) {
        statusTimer.stop();
        statusText = message;
        statusTimer.start();
    }

    function formatBackendError(error) {
        const message = String(error ?? "Unknown Dux Calendar error");
        const deferred = message.match(/Google API retry deferred for ([0-9]+(?:\.[0-9]+)?)s/);
        if (!deferred)
            return message;

        const seconds = Math.max(1, Math.ceil(Number(deferred[1])));
        return "Google Tasks returned a temporary quota or server response. Dux Calendar deferred this write for about "
            + seconds + "s and did not retry it automatically to avoid duplicate tasks. Wait, press Refresh to check whether the task exists, and submit again only if it is still absent.\n\nDetails: "
            + message;
    }

    function reloadTasks() {
        if (!tasksBackend.connected || !root.validSelection) {
            taskItems = [];
            loading = false;
            return;
        }

        loading = true;
        tasksBackend.sendRequest("tasks.list", {
            "calendarId": root.taskCalendarId,
            "includeCompleted": true,
            "limit": 5000
        }, response => {
            loading = false;
            if (response && response.error) {
                errorText = formatBackendError(response.error);
                taskItems = [];
                return;
            }

            const items = (response.result || {}).tasks || [];
            taskItems = sortTaskItems(items
                .filter(task => task.status !== "cancelled" && task.calendarId === root.taskCalendarId)
                .map(task => ({
                    "id": task.id || "",
                    "calendarId": task.calendarId || "",
                    "title": task.summary || "(untitled)",
                    "description": task.description || "",
                    "completed": task.status === "completed",
                    "status": task.status || "needs_action",
                    "due": task.due ? new Date(task.due) : null,
                    "allDay": !!task.allDay
                })));
        });
    }

    function loadTaskOrder() {
        const orders = pluginData.taskOrderByCalendar || {};
        const saved = orders[taskCalendarId];
        taskOrder = Array.isArray(saved) ? saved.slice() : [];
    }

    function persistTaskOrder(ids) {
        if (!taskCalendarId)
            return;
        const orders = Object.assign({}, pluginData.taskOrderByCalendar || {});
        orders[taskCalendarId] = ids.slice();
        taskOrder = ids.slice();
        setData("taskOrderByCalendar", orders);
        taskItems = sortTaskItems(taskItems);
        showStatus("Order saved in this widget only.");
    }

    function sortTaskItems(items) {
        const sorted = items.slice();
        const positions = {};
        const originalPositions = {};
        for (let i = 0; i < taskOrder.length; i++)
            positions[taskOrder[i]] = i;
        for (let i = 0; i < items.length; i++)
            originalPositions[items[i].id] = i;

        // Keep actionable tasks first, completed tasks last. Within each
        // group, apply this widget instance's saved manual order.
        sorted.sort((a, b) => {
            const stateOrder = Number(!!a.completed) - Number(!!b.completed);
            if (stateOrder !== 0)
                return stateOrder;
            const aPosition = positions[a.id];
            const bPosition = positions[b.id];
            if (aPosition !== undefined && bPosition !== undefined)
                return aPosition - bPosition;
            if (aPosition !== undefined)
                return -1;
            if (bPosition !== undefined)
                return 1;
            return originalPositions[a.id] - originalPositions[b.id];
        });
        return sorted;
    }

    function openAddForm() {
        if (formOpen) {
            closeTaskForm();
            return;
        }
        editingTaskId = "";
        errorText = "";
        clearStatus();
        deleteConfirmTaskId = "";
        taskTitleInput.text = "";
        formOpen = true;
        Qt.callLater(() => taskTitleInput.forceActiveFocus());
    }

    function openEditForm(task) {
        if (!task || !task.id || !canWrite)
            return;
        editingTaskId = task.id;
        deleteConfirmTaskId = "";
        errorText = "";
        clearStatus();
        taskTitleInput.text = task.title || "";
        formOpen = true;
        Qt.callLater(() => {
            taskTitleInput.forceActiveFocus();
            taskTitleInput.selectAll();
        });
    }

    function closeTaskForm() {
        formOpen = false;
        editingTaskId = "";
        taskTitleInput.text = "";
    }

    function submitTaskForm() {
        const summary = String(taskTitleInput.text ?? "").trim();
        if (summary === "" || !canWrite || savingTask)
            return false;

        const updateId = editingTaskId;
        const taskListName = selectedCalendar.name;
        errorText = "";
        statusTimer.stop();
        statusText = (updateId !== "" ? "Updating task in " : "Adding task to ") + taskListName + "…";
        savingTask = true;

        const handleResponse = response => {
            savingTask = false;
            if (response && response.error) {
                clearStatus();
                errorText = formatBackendError(response.error);
                return;
            }

            closeTaskForm();
            showStatus((updateId !== "" ? "Task updated in " : "Task saved to ") + taskListName + ".");
            reloadTasks();
        };

        if (updateId !== "") {
            tasksBackend.updateTask(updateId, {
                "summary": summary
            }, handleResponse);
        } else {
            tasksBackend.createTask({
                "calendarId": taskCalendarId,
                "summary": summary
            }, handleResponse);
        }
        return true;
    }

    function toggleTask(task) {
        if (!canWrite || !task || !task.id || deletingTaskId === task.id || updatingTaskId !== "")
            return;

        const completed = !task.completed;
        errorText = "";
        clearStatus();
        updatingTaskId = task.id;
        taskItems = sortTaskItems(taskItems.map(item => item.id === task.id
            ? Object.assign({}, item, {
                "completed": completed,
                "status": completed ? "completed" : "needs_action"
            })
            : item));

        tasksBackend.completeTask(task.id, completed, response => {
            updatingTaskId = "";
            if (response && response.error) {
                errorText = formatBackendError(response.error);
                reloadTasks();
                return;
            }
            reloadTasks();
        });
    }

    function requestDelete(task) {
        if (!canWrite || !task || !task.id || deletingTaskId !== "")
            return;
        errorText = "";
        clearStatus();
        deleteConfirmTaskId = deleteConfirmTaskId === task.id ? "" : task.id;
    }

    function confirmDeleteTask(task) {
        if (!canWrite || !task || !task.id || deletingTaskId !== "")
            return;

        const taskId = task.id;
        const taskTitle = task.title || "Task";
        deletingTaskId = taskId;
        errorText = "";
        statusTimer.stop();
        statusText = "Deleting task…";

        tasksBackend.deleteTask(taskId, response => {
            deletingTaskId = "";
            if (response && response.error) {
                clearStatus();
                errorText = formatBackendError(response.error);
                return;
            }

            deleteConfirmTaskId = "";
            if (editingTaskId === taskId)
                closeTaskForm();
            showStatus(taskTitle + " deleted.");
            reloadTasks();
        });
    }

    Connections {
        target: tasksBackend

        function onConnectedChanged() {
            root.reloadTasks();
        }

        function onCalendarsChanged() {
            root.reloadTasks();
        }

        function onTasksChanged() {
            root.reloadTasks();
        }

        function onLastErrorChanged() {
            if (tasksBackend.lastError) {
                root.clearStatus();
                root.errorText = root.formatBackendError(tasksBackend.lastError);
            }
        }
    }

    onTaskCalendarIdChanged: {
        loadTaskOrder();
        errorText = "";
        clearStatus();
        deleteConfirmTaskId = "";
        closeTaskForm();
        Qt.callLater(root.reloadTasks);
    }
    onTaskAccountIdChanged: {
        errorText = "";
        clearStatus();
        deleteConfirmTaskId = "";
        closeTaskForm();
        Qt.callLater(root.reloadTasks);
    }

    onPluginDataChanged: loadTaskOrder()

    Component.onCompleted: {
        loadTaskOrder();
        Qt.callLater(root.reloadTasks);
    }

    CalendarDankBackend {
        id: tasksBackend
        enabled: true
        preferred: true
    }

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

    Rectangle {
        anchors.fill: parent
        z: 0
        radius: root.cardCornerRadius
        color: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)
    }

    Column {
        id: content
        anchors.fill: parent
        anchors.margins: Theme.spacingM
        anchors.topMargin: Theme.spacingM + Theme.spacingS
        spacing: Theme.spacingS
        z: 1

        Row {
            id: headerRow
            x: Theme.spacingS
            width: parent.width - Theme.spacingS * 2
            height: Theme.buttonHeightM
            spacing: Theme.spacingS

            Column {
                width: parent.width - refreshButton.width - addFormButton.width - parent.spacing * 2
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0

                StyledText {
                    width: parent.width
                    text: root.validSelection ? root.selectedCalendar.name : "Task list"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Theme.fontWeightBold
                    color: Theme.surfaceText
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                StyledText {
                    width: parent.width
                    text: root.validSelection
                        ? (root.selectedCalendar.accountName || root.selectedCalendar.accountId || "")
                        : "Choose an account and task list in widget settings"
                    font.pixelSize: Theme.fontSizeSmall
                    color: Theme.onSurfaceVariant
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            DActionButton {
                id: refreshButton
                anchors.verticalCenter: parent.verticalCenter
                buttonSize: Theme.buttonHeightM
                iconSize: Theme.iconSizeSmall
                iconName: "refresh"
                tooltipText: "Refresh tasks"
                enabled: tasksBackend.connected && root.validSelection && !root.loading
                onClicked: {
                    root.errorText = "";
                    root.clearStatus();
                    root.reloadTasks();
                }
            }

            Rectangle {
                id: addFormButton
                anchors.verticalCenter: parent.verticalCenter
                width: 40
                height: 40
                radius: Theme.cornerRadiusS
                color: enabled ? Theme.primary : Theme.withAlpha(Theme.primary, 0.38)
                enabled: root.canWrite && !root.savingTask && root.deletingTaskId === ""
                Accessible.name: root.formOpen ? "Close task editor" : "Add task"

                DIcon {
                    anchors.centerIn: parent
                    name: root.formOpen ? "close" : "add"
                    size: Theme.iconSizeLarge
                    color: Theme.onPrimary
                }

                StateLayer {
                    anchors.fill: parent
                    enabled: addFormButton.enabled
                    onClicked: root.openAddForm()
                }
            }
        }

        DDivider {
            id: taskDivider
            width: parent.width
            height: 1
            color: Theme.outline
            opacity: 0.35
        }

        Column {
            id: infoSection
            width: parent.width
            spacing: Theme.spacingXS

            StyledText {
                width: parent.width
                visible: !tasksBackend.connected
                text: tasksBackend.binaryExists
                    ? "Dux Calendar is not running. Start it, then refresh."
                    : "Dux Calendar is not installed or unavailable."
                color: Theme.onSurfaceVariant
                font.pixelSize: Theme.fontSizeSmall
                wrapMode: Text.WordWrap
            }

            StyledText {
                width: parent.width
                visible: tasksBackend.connected && !root.validSelection
                text: root.taskAccountId === "" || root.taskCalendarId === ""
                    ? "Select an account and task list from this widget's settings."
                    : "The saved task list is no longer available for this account. Choose another list in widget settings."
                color: Theme.onSurfaceVariant
                font.pixelSize: Theme.fontSizeSmall
                wrapMode: Text.WordWrap
            }

            StyledText {
                width: parent.width
                visible: root.statusText !== ""
                text: root.statusText
                color: Theme.primary
                font.pixelSize: Theme.fontSizeSmall
                wrapMode: Text.WordWrap
            }

            StyledText {
                width: parent.width
                visible: root.errorText !== ""
                text: root.errorText
                color: Theme.error
                font.pixelSize: Theme.fontSizeSmall
                wrapMode: Text.WordWrap
            }

            StyledText {
                width: parent.width
                visible: root.loading && root.validSelection
                text: "Loading tasks…"
                color: Theme.onSurfaceVariant
                font.pixelSize: Theme.fontSizeSmall
            }
        }

        DFlickable {
            id: taskScroller
            width: parent.width
            height: Math.max(72, parent.height - headerRow.height - taskDivider.height
                - infoSection.implicitHeight - taskForm.height - parent.spacing * 4)
            clip: true
            contentWidth: width
            contentHeight: taskRows.height
            boundsBehavior: Flickable.StopAtBounds
            interactive: taskRows.draggedItem === null && contentHeight > height
            showScrollBar: true

            Item {
                id: taskRows
                width: taskScroller.width
                height: 0

                property var draggedItem: null
                property bool orderChanged: false

                function sortedItems() {
                    const items = [];
                    for (let i = 0; i < taskRepeater.count; i++) {
                        const item = taskRepeater.itemAt(i);
                        if (item)
                            items.push(item);
                    }
                    items.sort((a, b) => a.visualIndex - b.visualIndex);
                    return items;
                }

                function updateLayout() {
                    const items = sortedItems();
                    let currentY = 0;
                    for (let i = 0; i < items.length; i++) {
                        if (!items[i].isDragging)
                            items[i].y = currentY;
                        currentY += items[i].height + Theme.spacingXS;
                    }
                    taskRows.height = items.length > 0
                        ? Math.max(0, currentY - Theme.spacingXS)
                        : (emptyTaskState.visible ? emptyTaskState.implicitHeight : 0);
                }

                function resetAndLayout() {
                    const items = sortedItems();
                    for (let i = 0; i < items.length; i++) {
                        items[i].visualIndex = i;
                        items[i].isDragging = false;
                    }
                    draggedItem = null;
                    orderChanged = false;
                    updateLayout();
                }

                function checkAndReorder(dragged) {
                    const items = sortedItems();
                    let swapped = false;

                    const targetY = index => {
                        let y = 0;
                        for (let i = 0; i < index; i++)
                            y += items[i].height + Theme.spacingXS;
                        return y;
                    };

                    for (;;) {
                        const draggedIndex = items.indexOf(dragged);
                        if (draggedIndex < 0)
                            break;

                        let neighbourIndex = -1;
                        if (draggedIndex > 0) {
                            const previous = items[draggedIndex - 1];
                            if (previous.modelData.completed === dragged.modelData.completed
                                    && dragged.y < targetY(draggedIndex - 1) + previous.height / 2)
                                neighbourIndex = draggedIndex - 1;
                        }

                        if (neighbourIndex < 0 && draggedIndex < items.length - 1) {
                            const next = items[draggedIndex + 1];
                            if (next.modelData.completed === dragged.modelData.completed
                                    && dragged.y + dragged.height > targetY(draggedIndex + 1) + next.height / 2)
                                neighbourIndex = draggedIndex + 1;
                        }

                        if (neighbourIndex < 0)
                            break;

                        const neighbour = items[neighbourIndex];
                        const previousIndex = dragged.visualIndex;
                        dragged.visualIndex = neighbour.visualIndex;
                        neighbour.visualIndex = previousIndex;
                        items[draggedIndex] = neighbour;
                        items[neighbourIndex] = dragged;
                        orderChanged = true;
                        swapped = true;
                    }

                    if (swapped)
                        updateLayout();
                }

                function saveNewOrder() {
                    const orderedIds = sortedItems()
                        .map(item => item.modelData?.id ?? "")
                        .filter(id => id !== "");
                    orderChanged = false;
                    if (orderedIds.length > 0)
                        root.persistTaskOrder(orderedIds);
                    updateLayout();
                }

                Repeater {
                    id: taskRepeater
                    model: root.taskItems

                    onModelChanged: Qt.callLater(taskRows.resetAndLayout)

                    delegate: Rectangle {
                        id: taskItem
                        required property int index
                        required property var modelData

                        property int visualIndex: index
                        property bool isDragging: false

                        width: taskRows.width
                        height: Math.max(42, taskText.implicitHeight + Theme.spacingS * 2)
                        radius: Theme.cornerRadiusS
                        color: Theme.withAlpha(Theme.chipSurface, modelData.completed ? 0.3 : 0.58)
                        z: isDragging ? 100 : visualIndex

                        onIndexChanged: visualIndex = index
                        onYChanged: {
                            if (isDragging)
                                taskRows.checkAndReorder(taskItem);
                        }
                        onHeightChanged: Qt.callLater(taskRows.updateLayout)

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingXS
                            anchors.rightMargin: Theme.spacingXS
                            spacing: Theme.spacingXS

                            DIcon {
                                id: dragHandle
                                width: Theme.iconSizeSmall
                                height: Theme.iconSizeSmall
                                anchors.verticalCenter: parent.verticalCenter
                                name: "drag_indicator"
                                size: Theme.iconSizeSmall
                                color: taskItem.isDragging ? Theme.primary : Theme.onSurfaceVariant

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -Theme.spacingXS
                                    hoverEnabled: true
                                    cursorShape: Qt.SizeAllCursor
                                    preventStealing: true
                                    enabled: root.canWrite && !root.savingTask
                                        && root.deletingTaskId === "" && root.updatingTaskId === ""
                                    drag.target: taskItem
                                    drag.axis: Drag.YAxis
                                    drag.minimumY: 0
                                    drag.maximumY: Math.max(0, taskRows.height - taskItem.height)

                                    onPressed: {
                                        taskRows.draggedItem = taskItem;
                                        taskRows.orderChanged = false;
                                        taskItem.isDragging = true;
                                    }
                                    onReleased: {
                                        taskItem.isDragging = false;
                                        taskRows.draggedItem = null;
                                        if (taskRows.orderChanged)
                                            taskRows.saveNewOrder();
                                        else
                                            taskRows.updateLayout();
                                    }
                                    onCanceled: {
                                        taskItem.isDragging = false;
                                        taskRows.resetAndLayout();
                                    }
                                }
                            }

                            DActionButton {
                                id: completeButton
                                anchors.verticalCenter: parent.verticalCenter
                                buttonSize: 34
                                iconSize: Theme.iconSizeSmall
                                iconName: modelData.completed ? "check_box" : "check_box_outline_blank"
                                iconColor: modelData.completed ? Theme.primary : Theme.onSurfaceVariant
                                Accessible.name: modelData.completed ? "Mark task as not done" : "Mark task as done"
                                enabled: root.canWrite && !root.savingTask && root.deletingTaskId === "" && root.updatingTaskId === ""
                                onClicked: root.toggleTask(modelData)
                            }

                            Column {
                                id: taskText
                                width: parent.width - dragHandle.width - completeButton.buttonSize
                                    - rowActions.width - parent.spacing * 3
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.spacingXXS

                                StyledText {
                                    width: parent.width
                                    text: modelData.title
                                    font.pixelSize: Theme.fontSizeMedium
                                    color: modelData.completed ? Theme.onSurfaceVariant : Theme.surfaceText
                                    opacity: modelData.completed ? 0.72 : 1
                                    elide: Text.ElideRight
                                    maximumLineCount: 2
                                    wrapMode: Text.Wrap
                                }

                                StyledText {
                                    width: parent.width
                                    visible: root.deleteConfirmTaskId === modelData.id
                                    text: "Delete this task? This cannot be undone."
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.error
                                    wrapMode: Text.WordWrap
                                }

                                StyledText {
                                    width: parent.width
                                    visible: root.deleteConfirmTaskId !== modelData.id && !!modelData.due
                                    text: modelData.due ? Qt.formatDate(modelData.due, "ddd, MMM d") : ""
                                    font.pixelSize: Theme.fontSizeSmall
                                    color: Theme.onSurfaceVariant
                                }
                            }

                            Row {
                                id: rowActions
                                width: editButton.buttonSize * 2 + spacing
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.spacingXXS

                                DActionButton {
                                    id: editButton
                                    buttonSize: 30
                                    iconSize: Theme.iconSizeSmall
                                    iconName: "edit"
                                    tooltipText: "Edit task"
                                    Accessible.name: "Edit task"
                                    visible: root.deleteConfirmTaskId !== modelData.id
                                    enabled: root.canWrite && !root.savingTask && root.deletingTaskId === "" && root.updatingTaskId === ""
                                    onClicked: root.openEditForm(modelData)
                                }

                                DActionButton {
                                    id: deleteButton
                                    buttonSize: 30
                                    iconSize: Theme.iconSizeSmall
                                    iconName: "delete"
                                    iconColor: Theme.error
                                    tooltipText: "Delete task"
                                    Accessible.name: "Delete task"
                                    visible: root.deleteConfirmTaskId !== modelData.id
                                    enabled: root.canWrite && !root.savingTask && root.deletingTaskId === "" && root.updatingTaskId === ""
                                    onClicked: root.requestDelete(modelData)
                                }

                                DActionButton {
                                    buttonSize: 30
                                    iconSize: Theme.iconSizeSmall
                                    iconName: "check"
                                    iconColor: Theme.onPrimary
                                    backgroundColor: Theme.error
                                    tooltipText: "Confirm delete"
                                    Accessible.name: "Confirm delete task"
                                    visible: root.deleteConfirmTaskId === modelData.id
                                    enabled: root.canWrite && !root.savingTask && root.deletingTaskId === "" && root.updatingTaskId === ""
                                    onClicked: root.confirmDeleteTask(modelData)
                                }

                                DActionButton {
                                    buttonSize: 30
                                    iconSize: Theme.iconSizeSmall
                                    iconName: "close"
                                    tooltipText: "Cancel delete"
                                    Accessible.name: "Cancel delete task"
                                    visible: root.deleteConfirmTaskId === modelData.id
                                    enabled: root.deletingTaskId === "" && !root.savingTask
                                    onClicked: root.requestDelete(modelData)
                                }
                            }
                        }
                    }
                }

                StyledText {
                    id: emptyTaskState
                    width: taskRows.width
                    visible: root.taskItems.length === 0 && !root.loading && root.validSelection
                    text: "No tasks in this list yet."
                    color: Theme.onSurfaceVariant
                    font.pixelSize: Theme.fontSizeSmall
                }

                Component.onCompleted: Qt.callLater(taskRows.updateLayout)
            }
        }

        Column {
            id: taskForm
            width: parent.width
            height: root.formOpen ? implicitHeight : 0
            visible: root.formOpen
            spacing: Theme.spacingXS

            StyledText {
                width: parent.width
                text: root.editingTaskId !== "" ? "Edit task" : "New task"
                font.pixelSize: Theme.fontSizeMedium
                font.weight: Theme.fontWeightMedium
                color: Theme.surfaceText
            }

            DTextField {
                id: taskTitleInput
                width: parent.width
                enabled: root.canWrite && !root.savingTask
                placeholderText: "Task title"
                onAccepted: root.submitTaskForm()
                Keys.onReturnPressed: event => {
                    event.accepted = true;
                    root.submitTaskForm();
                }
                Keys.onEnterPressed: event => {
                    event.accepted = true;
                    root.submitTaskForm();
                }
            }

            Row {
                width: parent.width
                spacing: Theme.spacingXS

                Item {
                    width: parent.width - cancelFormButton.width - saveTaskButton.width - parent.spacing * 2
                    height: 1
                }

                DButton {
                    id: cancelFormButton
                    width: 76
                    height: 36
                    text: "Cancel"
                    variant: "text"
                    enabled: !root.savingTask
                    onClicked: root.closeTaskForm()
                }

                DButton {
                    id: saveTaskButton
                    width: 76
                    height: 36
                    text: root.savingTask ? "Saving…" : "Save"
                    backgroundColor: Theme.primary
                    textColor: Theme.onPrimary
                    enabled: root.canWrite && !root.savingTask && taskTitleInput.text.trim() !== ""
                    onClicked: root.submitTaskForm()
                }
            }
        }
    }
}
