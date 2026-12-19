"""Smoke-check the real Swift entry-point and permissions; no Apple simulator required."""
from pathlib import Path
import sys
import unittest

repo = Path(sys.argv.pop(1)) if len(sys.argv) == 2 else Path(__file__).resolve().parents[1]

class ShortcutArtworkTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.icon_tab = (repo / "App/Icons/IconsView.swift").read_text()
        cls.auto = (repo / "App/Themes/AutoSetup.swift").read_text()
        cls.guide = cls.auto.split("struct ShortcutIconsSheet: View", 1)[1].split("/// Apple only lets you add widgets", 1)[0]

    def test_primary_action_opens_apple_guide_not_profile(self):
        action = self.icon_tab.split("private var buildBar: some View", 1)[1].split("// MARK: - Export", 1)[0]
        self.assertIn("showAppShortcuts = true", action)
        self.assertIn(".disabled(store.shortcutArtworkApps.isEmpty)", action)
        self.assertNotIn("showExport = true", action)
        self.assertIn(".sheet(isPresented: $showAppShortcuts) { ShortcutIconsSheet(theme: theme) }", self.icon_tab)
        self.assertIn("Advanced: web clip profile", self.icon_tab)

    def test_artwork_is_not_dependent_on_the_web_clip_url(self):
        self.assertIn("saved.selected.compactMap { app($0) }", self.auto)
        self.assertIn("var apps: [CatalogApp] { store.shortcutArtworkApps }", self.guide)
        self.assertNotIn("ProfileServer", self.guide)
        self.assertNotIn("InstalledApps", self.guide)

    def test_native_action_and_home_screen_confirmation_are_explicit(self):
        self.assertIn('URL(string: "shortcuts://create-shortcut")', self.auto)
        self.assertIn("openURL(AutoSetup.newShortcut)", self.guide)
        self.assertIn("Open App action", self.guide)
        self.assertIn("Add to Home Screen", self.guide)
        self.assertIn("Choose Photo", self.guide)
        self.assertNotIn(".onAppear", self.guide)
        self.assertNotIn(".task {", self.guide)
        self.assertIn('Label(saving ? "Saving…"', self.guide)
        self.assertIn(".disabled(saving)", self.guide)

    def test_failed_or_denied_photo_save_never_triggers_handoff(self):
        self.assertIn("PHPhotoLibrary.requestAuthorization(for: .addOnly)", self.guide)
        self.assertIn("guard status == .authorized || status == .limited else", self.guide)
        self.assertNotIn("UIImageWriteToSavedPhotosAlbum", self.guide)
        transaction = self.guide.split("try await PHPhotoLibrary.shared().performChanges", 1)[1]
        self.assertIn("PHAssetCreationRequest.forAsset().addResource", transaction)
        self.assertRegex(transaction, r"} catch {[^}]*return[^}]*}")
        self.assertLess(transaction.index("savedIDs.formUnion"), transaction.index("if thenOpen { openEditor() }"))
        self.assertIn("saveIcons(nextBatch, thenOpen: false)", self.guide)
        self.assertIn("unsaved.prefix(24)", self.guide)

if __name__ == "__main__":
    unittest.main()
