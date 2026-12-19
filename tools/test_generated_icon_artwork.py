"""Verify icon editor wiring and target isolation without pretending to exercise Apple's model."""
from pathlib import Path
import sys
import unittest

repo = Path(sys.argv.pop(1)) if len(sys.argv) == 2 else Path(__file__).resolve().parents[1]

class GeneratedIconsTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.src = (repo / "App/Icons/IconsView.swift").read_text()
        cls.engine = (repo / "App/Icons/IconEngine.swift").read_text()
        cls.generator = cls.src.partition("private struct GenerateIconArtwork: View")[2].partition("struct IconEditSheet")[0]
        cls.edit = cls.src.split("struct IconEditSheet: View", 1)[1].split("// MARK: - Add any app", 1)[0]
        cls.add = cls.src.split("struct AddAppSheet: View", 1)[1].split("// MARK: - Home screen preview", 1)[0]

    def test_generated_artwork_is_opt_in_and_unavailable_falls_back(self):
        self.assertIn("if supportsImagePlayground", self.generator)
        self.assertIn("Button {", self.generator)
        self.assertIn(".nativeThemeImageSheet(isPresented: $isPresented, prompt: prompt)", self.generator)
        self.assertIn("case .cancelled: break", self.generator)
        self.assertIn('Text("Image Playground is unavailable.', self.generator)
        self.assertNotIn(".onAppear", self.generator)
        for forbidden in ("UIApplication.shared.open", "ProfileServer", "URLSession", "store.saved"):
            self.assertNotIn(forbidden, self.generator)

    def test_existing_artwork_preview_cancel_and_explicit_save(self):
        self.assertIn("GenerateIconArtwork(", self.edit)
        self.assertIn("custom: artwork", self.edit)
        self.assertIn("artworkDraft = .replace(image)", self.edit)
        before_save, save = self.edit.split("private func save()", 1)
        self.assertNotIn("store.setPhoto(", before_save)
        self.assertIn("case .replace(let image): artworkSaved = store.setPhoto(image, for: app.id)", save)
        self.assertIn("case .remove: artworkSaved = store.setPhoto(nil, for: app.id)", save)
        self.assertIn("urlOverrides[app.id] = (u.isEmpty || u == app.url) ? nil : u", save)
        self.assertIn('Button("Cancel") { dismiss() }', before_save)
        self.assertIn("IconMakerSheet", before_save)
        self.assertIn("useGlyph(", before_save)

    def test_failure_keeps_current_artwork_and_target(self):
        save = self.edit.split("private func save()", 1)[1]
        self.assertLess(save.index("guard artworkSaved"), save.index("store.saved.urlOverrides"))
        self.assertIn("store.removeCustom(added.id)", self.add)
        self.assertIn("try data.write(to: path, options: .atomic)", self.engine)
        self.assertIn("guard let data = square.pngData() else { return false }", self.engine)

    def test_new_artwork_is_attached_to_just_created_app(self):
        self.assertIn("GenerateIconArtwork(", self.add)
        self.assertIn("custom: artwork", self.add)
        self.assertIn("let added = store.addCustom(name: name.trimmingCharacters(in: .whitespaces), url: link.trimmingCharacters(in: .whitespaces), symbol: symbol)", self.add)
        self.assertIn("store.setPhoto(artwork, for: added.id)", self.add)
        self.assertIn("PhotosPicker(", self.add)
        self.assertIn("symbol = s; artwork = nil", self.add)
        self.assertIn('Button("Cancel") { dismiss() }', self.add)
        self.assertIn("func addCustom(name: String, url: String, symbol: String) -> CatalogApp", self.engine)
        self.assertIn("saved.selected.insert(app.id, at: 0)\n        return app", self.engine)

if __name__ == "__main__":
    unittest.main()
