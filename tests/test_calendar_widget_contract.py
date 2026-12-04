"""Contract tests for the dynamic DMS Calendar desktop widget."""

import json
import unittest
from pathlib import Path


DUXPLUGINS_ROOT = Path(__file__).resolve().parents[1]
PLUGIN_ROOT = DUXPLUGINS_ROOT / "Calendar-Widget"
MANIFEST_PATH = PLUGIN_ROOT / "plugin.json"


class CalendarPluginContractTests(unittest.TestCase):
    def load_manifest(self):
        self.assertTrue(MANIFEST_PATH.is_file(), "Calendar-Widget/plugin.json must exist")
        return json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))

    def resolve_plugin_path(self, relative_path):
        self.assertIsInstance(relative_path, str)
        self.assertTrue(relative_path.startswith("./"))
        resolved = (PLUGIN_ROOT / relative_path[2:]).resolve()
        self.assertTrue(
            resolved.is_relative_to(PLUGIN_ROOT.resolve()),
            "Manifest paths must stay inside the plugin directory",
        )
        self.assertTrue(resolved.is_file(), f"Manifest target does not exist: {relative_path}")

    def test_manifest_declares_a_desktop_calendar_widget(self):
        manifest = self.load_manifest()

        self.assertEqual(manifest["id"], "desktopCalendar")
        self.assertEqual(manifest["name"], "Calendar Desktop Widget")
        self.assertEqual(manifest["type"], "desktop")
        self.assertEqual(manifest["version"], "0.1.3")
        self.assertEqual(manifest["requires_dms"], ">=2.2.0")
        self.assertIn("desktop-widget", manifest["capabilities"])
        self.assertIn("calendar", manifest["capabilities"])

    def test_manifest_component_and_settings_targets_resolve(self):
        manifest = self.load_manifest()

        self.resolve_plugin_path(manifest["component"])
        self.resolve_plugin_path(manifest["settings"])

    def test_settings_permissions_and_instance_settings_are_present(self):
        manifest = self.load_manifest()
        settings = (PLUGIN_ROOT / "CalendarDesktopSettings.qml").read_text(encoding="utf-8")

        self.assertIn("settings_read", manifest["permissions"])
        self.assertIn("settings_write", manifest["permissions"])
        self.assertIn('pluginId: "desktopCalendar"', settings)
        self.assertIn('settingKey: "cardOpacity"', settings)
        self.assertIn('settingKey: "cardCornerRadius"', settings)

    def test_widget_hosts_the_installed_dashboard_calendar_components(self):
        component = (PLUGIN_ROOT / "CalendarDesktopWidget.qml").read_text(encoding="utf-8")

        self.assertIn("import qs.Widgets", component)
        self.assertIn("import qs.Modules.DDash.Overview", component)
        self.assertIn("CalendarOverviewCard {", component)
        self.assertIn("CalendarEventDetail {", component)
        self.assertIn("CalendarEventEditor {", component)
        self.assertIn("CalendarService.deleteEvent", component)
        self.assertIn('color: "transparent"', component)

    def test_card_settings_are_background_only_and_sources_are_not_bundled(self):
        component = (PLUGIN_ROOT / "CalendarDesktopWidget.qml").read_text(encoding="utf-8")

        self.assertIn("Theme.withAlpha(Theme.hostSurface, root.cardOpacity)", component)
        self.assertIn("radius: root.cardCornerRadius", component)
        self.assertNotIn("opacity: root.cardOpacity", component)
        self.assertNotIn('import "../', component)
        self.assertFalse((PLUGIN_ROOT / "Media").exists())

    def test_widget_registers_a_region_for_global_dms_blur(self):
        component = (PLUGIN_ROOT / "CalendarDesktopWidget.qml").read_text(encoding="utf-8")

        self.assertIn("import Quickshell", component)
        self.assertIn("import qs.Services", component)
        self.assertIn("import qs.Widgets", component)
        self.assertIn("WindowBlur {", component)
        self.assertIn("targetWindow: root.QsWindow.window", component)
        self.assertIn("root.QsWindow.window.itemPosition(root)", component)
        self.assertIn("blurEnabled: BlurService.enabled", component)
        self.assertIn("blurWidth: root.width", component)
        self.assertIn("blurHeight: root.height", component)
        self.assertIn("blurRadius: root.cardCornerRadius", component)


if __name__ == "__main__":
    unittest.main()
