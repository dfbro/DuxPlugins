"""Contract tests for the Dux Calendar-backed Task List desktop widget."""

import json
import unittest
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
PLUGIN = ROOT / "TaskList-Widget"
MANIFEST_PATH = PLUGIN / "plugin.json"


class TaskListPluginContractTests(unittest.TestCase):
    def load_manifest(self):
        self.assertTrue(MANIFEST_PATH.is_file())
        return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    def test_manifest_declares_task_list_desktop_plugin(self):
        manifest = self.load_manifest()
        self.assertEqual(manifest["id"], "desktopTaskList")
        self.assertEqual(manifest["type"], "desktop")
        self.assertEqual(manifest["version"], "0.3.0")
        self.assertEqual(manifest["component"], "./TaskListDesktopWidget.qml")
        self.assertEqual(manifest["settings"], "./TaskListDesktopSettings.qml")
        self.assertIn("desktop-widget", manifest["capabilities"])
        self.assertIn("task-list", manifest["capabilities"])
        self.assertIn("settings_read", manifest["permissions"])
        self.assertIn("settings_write", manifest["permissions"])

    def test_manifest_targets_exist(self):
        manifest = self.load_manifest()
        for key in ("component", "settings"):
            relative = manifest[key]
            self.assertTrue(relative.startswith("./"))
            target = (PLUGIN / relative[2:]).resolve()
            self.assertTrue(target.is_relative_to(PLUGIN.resolve()))
            self.assertTrue(target.is_file(), relative)

    def test_widget_inherits_global_blur_and_has_card_defaults(self):
        component = (PLUGIN / "TaskListDesktopWidget.qml").read_text(encoding="utf-8")
        self.assertIn("import Quickshell", component)
        self.assertIn("import qs.Services", component)
        self.assertIn("import qs.DCommon.Widgets", component)
        self.assertIn("import qs.Widgets", component)
        self.assertIn("WindowBlur {", component)
        self.assertIn("targetWindow: root.QsWindow.window", component)
        self.assertIn("root.QsWindow.window.itemPosition(root)", component)
        self.assertIn("blurEnabled: BlurService.enabled", component)
        self.assertIn("pluginData.cardOpacity ?? 80", component)
        self.assertIn("pluginData.cardCornerRadius ?? 28", component)
        self.assertIn("property bool acceptsKeyboardFocus: true", component)

    def test_widget_uses_explicit_duxc_calendar_task_list_and_completion(self):
        component = (PLUGIN / "TaskListDesktopWidget.qml").read_text(encoding="utf-8")
        self.assertIn("CalendarDankBackend {", component)
        self.assertIn('"calendarId": root.taskCalendarId', component)
        self.assertIn('"calendarId": taskCalendarId', component)
        self.assertIn("tasksBackend.createTask", component)
        self.assertIn("tasksBackend.updateTask", component)
        self.assertIn("tasksBackend.deleteTask", component)
        self.assertIn("tasksBackend.completeTask", component)
        self.assertIn("root.toggleTask(modelData)", component)
        self.assertIn("function submitTaskForm()", component)
        self.assertIn("function openAddForm()", component)
        self.assertIn("function openEditForm(task)", component)
        self.assertIn("function confirmDeleteTask(task)", component)
        self.assertIn("function requestDelete(task)", component)
        self.assertIn("function sortTaskItems(items)", component)
        self.assertIn("Number(!!a.completed) - Number(!!b.completed)", component)
        self.assertIn("taskItems = sortTaskItems(taskItems.map", component)
        self.assertIn("taskOrderByCalendar", component)
        self.assertIn('setData("taskOrderByCalendar", orders)', component)
        self.assertIn("function checkAndReorder(dragged)", component)
        self.assertIn("drag.target: taskItem", component)
        self.assertIn("drag.axis: Drag.YAxis", component)
        self.assertIn("root.persistTaskOrder(orderedIds)", component)
        self.assertIn("Order saved in this widget only.", component)
        self.assertIn("DFlickable {", component)
        self.assertNotIn("DDivider", component)
        self.assertNotIn("taskDivider", component)
        self.assertIn("function formatBackendError(error)", component)
        self.assertIn("function clearStatus()", component)
        self.assertIn("function showStatus(message)", component)
        self.assertIn("interval: 3000", component)
        self.assertIn("onTriggered: root.statusText = \"\"", component)
        self.assertIn("statusTimer.start()", component)
        self.assertIn("Google API retry deferred for", component)
        self.assertIn("temporary quota or server response", component)
        self.assertIn("did not retry it automatically to avoid duplicate tasks", component)
        self.assertIn("submit again only if it is still absent", component)
        self.assertIn("onAccepted: root.submitTaskForm()", component)
        self.assertIn("Keys.onReturnPressed", component)
        self.assertIn("Keys.onEnterPressed", component)
        self.assertIn("id: addFormButton", component)
        self.assertIn('name: root.formOpen ? "close" : "add"', component)
        self.assertIn("width: 40", component)
        self.assertIn("height: 40", component)
        self.assertIn("radius: Theme.cornerRadiusS", component)
        self.assertIn("size: Theme.iconSizeLarge", component)
        self.assertIn("color: Theme.withAlpha(Theme.chipSurface, modelData.completed ? 0.3 : 0.58)", component)
        self.assertIn("opacity: modelData.completed ? 0.72 : 1", component)
        self.assertIn('iconName: "edit"', component)
        self.assertIn('iconName: "delete"', component)
        self.assertIn("Delete this task? This cannot be undone.", component)
        self.assertIn("showScrollBar: true", component)
        self.assertIn("contentHeight: taskRows.height", component)
        self.assertIn("interactive: taskRows.draggedItem === null && contentHeight > height", component)
        self.assertIn("taskCalendarId", component)
        self.assertIn("x: Theme.spacingS", component)
        self.assertIn("width: parent.width - Theme.spacingS * 2", component)
        self.assertIn("anchors.topMargin: Theme.spacingM + Theme.spacingS", component)
        self.assertIn("selectedCalendar.accountId === root.taskAccountId", component)
        self.assertNotIn("CalendarService.addTaskForDate", component)
        self.assertNotIn("niri-calendar-todo", component)
        self.assertNotIn("defaultTaskCalendarId", component)

    def test_settings_store_account_and_task_list_per_plugin_instance(self):
        settings = (PLUGIN / "TaskListDesktopSettings.qml").read_text(encoding="utf-8")
        self.assertIn('pluginId: "desktopTaskList"', settings)
        self.assertIn('root.saveValue("taskAccountId"', settings)
        self.assertIn('root.saveValue("taskCalendarId"', settings)
        self.assertIn("CalendarService.calendars", settings)
        self.assertIn("calendar.holdsTasks", settings)
        self.assertIn("calendar.accountId", settings)
        self.assertIn('settingKey: "cardOpacity"', settings)
        self.assertIn("defaultValue: 80", settings)
        self.assertIn('settingKey: "cardCornerRadius"', settings)
        self.assertIn("defaultValue: 28", settings)


if __name__ == "__main__":
    unittest.main()
