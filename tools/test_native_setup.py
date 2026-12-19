"""Static entry-point regression guard; on-device XCTest remains necessary for native presentation."""
from pathlib import Path
from unittest import TestCase, main

ROOT = Path(__file__).resolve().parents[1]
def source(p):
    return (ROOT / p).read_text()

class NativeSetupTests(TestCase):
    @classmethod
    def setUpClass(cls):
        cls.all = source("App/Themes/ApplyAll.swift")
        cls.quick = cls.all.split("struct ApplyAllSheet: View {")[1].split("struct AdvancedApplySheet: View {")[0]
        cls.advanced = cls.all.split("struct AdvancedApplySheet: View {")[1]

    def test_apply_entry_never_opens_profile_or_requests_permission(self):
        home = source("App/Home/HomeView.swift")
        detail = source("App/Themes/ThemesView.swift")
        self.assertIn("plugd.home.setup", home)
        self.assertIn("plugd.theme.apply", detail)
        self.assertRegex(detail, r"if app.themeID != cur.id \{ app.apply\(cur\) \}\s+applyAll = true")
        photo = source("App/Themes/PhotoTheme.swift")
        self.assertIn("save(t); applyAll = true", photo)
        self.assertIn("app.apply(t)", photo)
        self.assertIn("ApplyAllSheet(theme: t)", photo)
        for forbidden in ("ProfileServer", "IconPackBuilder", "IconStore", "AutoSetup.", "authorizationStatus", "openURL", ".onAppear", ".task {"):
            self.assertNotIn(forbidden, self.quick)
        self.assertIn('Button { Task { await saveWallpaper() } }', self.quick)
        self.assertIn('try await WallpaperMaker.save(', self.quick)
        self.assertIn('case .widgets: WidgetGuideSheet', self.quick)
        self.assertIn('@State private var extras = false', self.quick)
        self.assertIn('DisclosureGroup(isExpanded: $extras)', self.quick)

    def test_advanced_still_needs_explicit_selection_and_separate_consent(self):
        self.assertNotIn("PreviewApps", self.advanced)
        self.assertNotIn("store.setPicked(", self.advanced)
        self.assertIn("var includeLaunchers: Bool? = nil", self.all)
        self.assertIn("guard choices.includeLaunchers == true, !apps.isEmpty else", self.advanced)
        self.assertIn("if choices.includeLaunchers != true {", self.advanced)
        self.assertIn("private var apps: [CatalogApp] { store.selectedApps }", self.advanced)
        run = self.advanced.split("private func run() {")[1].split("private func retry")[0]
        self.assertNotIn("openInstaller()", run)

    def test_onboarding_is_one_choice_and_apply(self):
        welcome = source("App/Onboarding/OnboardingView.swift")
        self.assertIn("plugd.welcome.apply", welcome)
        for forbidden in ("pages.count", "AutoSetup.", "ProfileServer", "WallpaperMaker.save", "Shortcut"):
            self.assertNotIn(forbidden, welcome)
        self.assertRegex(welcome, r"app.apply\(t\)\s+withAnimation \{ app.onboarded = true \}")

if __name__ == "__main__":
    main()
