"""Static integration contract; restore still needs an iPhone/Xcode runtime test."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]

class CheckpointTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.src = (ROOT / "App/Core/PlugdSetupCheckpoint.swift").read_text()
        cls.settings = (ROOT / "App/More/SettingsView.swift").read_text()

    def test_captures_plugd_settings_and_updates_matching_fields(self):
        capture, restore = self.src.split("@MainActor func restore")
        for field in ("themeID", "chargeStyle", "selected", "style",
                      "hideLabels", "monogram", "normalWallpaper", "chargingWallpaper"):
            with self.subTest(field=field):
                self.assertIn(field, capture)
                self.assertIn(field, restore)
        self.assertIn("UserDefaults.standard.removeObject(forKey: key)", restore)
        self.assertLess(restore.index("guard themes.contains"), restore.index("store.saved = icons"))
        self.assertLess(restore.index("guard [normalWallpaper"), restore.index("store.saved = icons"))
        self.assertIn("filter(availableIDs.contains)", restore)

    def test_checkpoint_is_manual_local_and_discloses_limits(self):
        for forbidden in ("ProfileServer", "IconPackBuilder", "openURL(", "PHPhotoLibrary",
                          "UIApplication", "PhotosPicker", "ImageRenderer", "FileManager"):
            self.assertNotIn(forbidden, self.src)
        for required in ('@AppStorage("plugd.setup.checkpoint.v1")', "JSONEncoder()", "JSONDecoder()",
                         "confirmReplace = true", "confirmRestore = true",
                         'Button("Restore") { restore() }', "positions", "this install"):
            self.assertIn(required, self.src)
        self.assertIn("SetupCheckpointView().environmentObject(app)", self.settings)

if __name__ == "__main__":
    unittest.main()
