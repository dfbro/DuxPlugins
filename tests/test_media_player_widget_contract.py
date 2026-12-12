"""Contract tests for the minimal DMS Media Player desktop adapter."""

import json
import unittest
from pathlib import Path


DUXPLUGINS_ROOT = Path(__file__).resolve().parents[1]
PLUGIN_ROOT = DUXPLUGINS_ROOT / "MediaPlayer-Widget"
MANIFEST_PATH = PLUGIN_ROOT / "plugin.json"


class MediaPlayerPluginManifestTests(unittest.TestCase):
    def load_manifest(self):
        self.assertTrue(MANIFEST_PATH.is_file(), "MediaPlayer-Widget/plugin.json must exist")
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
        return resolved

    def test_manifest_declares_the_desktop_plugin_identity(self):
        manifest = self.load_manifest()

        self.assertEqual(manifest["id"], "desktopMediaPlayer")
        self.assertEqual(manifest["type"], "desktop")
        self.assertEqual(manifest["name"], "Media Player Desktop Widget")
        self.assertEqual(manifest["version"], "0.3.2")

    def test_manifest_component_and_settings_paths_resolve(self):
        manifest = self.load_manifest()

        self.resolve_plugin_path(manifest["component"])
        self.resolve_plugin_path(manifest["settings"])

    def test_settings_permissions_are_declared(self):
        manifest = self.load_manifest()

        self.assertIn("settings_read", manifest["permissions"])
        self.assertIn("settings_write", manifest["permissions"])

    def test_plugin_uses_native_material_chrome_without_dashboard_style_dependency(self):
        component = (PLUGIN_ROOT / "MediaPlayerDesktopWidget.qml").read_text(encoding="utf-8")

        self.assertTrue((PLUGIN_ROOT / "MediaPlayerDesktopSettings.qml").is_file())
        self.assertIn("import qs.Modules.DDash.Media", component)
        self.assertIn("MaterialChrome {", component)
        self.assertIn("MediaPresentation {", component)
        self.assertIn("MediaEmptyState", component)
        self.assertIn('DashRegistry.resolvedOptions("media")', component)
        self.assertIn("property var activePlayer: MprisController.activePlayer", component)
        self.assertIn("readonly property var presentation: mediaPresentation.current", component)
        self.assertIn("function setVolume(ratio)", component)
        self.assertIn("function toggleLyrics(opener)", component)
        self.assertIn("surfaceColor: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)", component)
        self.assertIn("backdropRadius: root.cardCornerRadius", component)
        self.assertNotIn("MediaPlayerTab {", component)
        self.assertNotIn("playerStyle", component)
        self.assertFalse((PLUGIN_ROOT / "Media").exists())
        self.assertFalse((PLUGIN_ROOT / "MediaPlayerDesktopTab.qml").exists())

    def test_widget_registers_a_region_for_global_dms_blur(self):
        component = (PLUGIN_ROOT / "MediaPlayerDesktopWidget.qml").read_text(encoding="utf-8")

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

    def test_card_settings_are_instance_scoped_and_background_only(self):
        settings = (PLUGIN_ROOT / "MediaPlayerDesktopSettings.qml").read_text(encoding="utf-8")
        component = (PLUGIN_ROOT / "MediaPlayerDesktopWidget.qml").read_text(encoding="utf-8")

        self.assertIn('settingKey: "cardOpacity"', settings)
        self.assertIn('settingKey: "cardCornerRadius"', settings)
        self.assertIn("Theme.withAlpha(Theme.hostSurface, root.cardOpacity)", component)
        self.assertIn("backdropRadius: root.cardCornerRadius", component)
        self.assertIn("MaterialChrome {", component)
        self.assertNotIn("opacity: root.cardOpacity", component)

    def test_idle_state_keeps_a_theme_aware_card_surface_visible(self):
        component = (PLUGIN_ROOT / "MediaPlayerDesktopWidget.qml").read_text(encoding="utf-8")

        self.assertIn("Rectangle {\n        id: idleBackground", component)
        self.assertIn("visible: root.idle", component)
        self.assertIn("color: Theme.withAlpha(Theme.hostSurface, root.cardOpacity)", component)
        self.assertIn("radius: root.cardCornerRadius", component)
        self.assertIn("border.width: Theme.layerOutlineWidth", component)
        self.assertIn("border.color: Theme.outlineMedium", component)


if __name__ == "__main__":
    unittest.main()
