"""Pipeline checks for the native Create tab. This does not test Apple image generation."""
from pathlib import Path
import unittest

ROOT = Path(__file__).resolve().parents[1]

class CreateContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.src = (ROOT / "App/Create/CreateView.swift").read_text()
        cls.app = (ROOT / "App/PlugdApp.swift").read_text()

    def test_native_gate_and_photo_fallback(self):
        self.assertIn('supportsImagePlayground && !promptText.isEmpty && !busy', self.src)
        self.assertIn('guard canGenerate else { return }', self.src)
        self.assertIn('guard !Task.isCancelled, photo == item else', self.src)
        self.assertIn('.nativeThemeImageSheet(isPresented: $showArt, prompt: sentPrompt, format: .wallpaper', self.src)
        self.assertIn('PhotosPicker(selection: $photo, matching: .images)', self.src)
        self.assertIn('PhotoBank.thumbnail(data, maxSide: 1600)', self.src)
        self.assertNotIn('ProfileServer', self.src)

    def test_cancel_and_preview_have_no_persistence(self):
        before, commit = self.src.split('private func apply(_ draft: Draft)')
        self.assertIn('case .cancelled:', before)
        for call in ('PhotoBank.save(', 'app.saveCustomTheme(', 'app.apply('):
            self.assertNotIn(call, before)
        self.assertIn('.accessibilityIdentifier("plugd.create.apply")', before)
        self.assertIn("guard savedDraftID != draft.id", commit)
        self.assertIn("PhotoBank.delete([wallpaper])", commit)
        self.assertLess(commit.index("PhotoBank.delete([wallpaper])"), commit.index("app.saveCustomTheme(theme)"))
        self.assertIn('names: [wallpaper, widget]', commit)

    def test_routes_preserved_with_create_visible_early(self):
        for tab in ("Home", "Themes", "Create", "Icons", "Walls", "Charge"):
            self.assertIn(f'Tab("{tab}",', self.app)
        self.assertLess(self.app.index('Tab("Create",'), self.app.index('Tab("Icons",'))
        self.assertIn('case "create": app.tab = .create', self.app)

if __name__ == "__main__":
    unittest.main()
