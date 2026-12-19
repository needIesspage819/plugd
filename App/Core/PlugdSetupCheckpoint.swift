import SwiftUI

/// Local Plugd preferences, not a copy of SpringBoard or any artwork.
struct PlugdSetupCheckpoint: Codable {
    let savedAt: Date
    let themeID: String
    let chargeStyle: ChargeStyle
    let launcherPicks: [String]
    let launcherStyle: IconStyle?
    let hideLabels: Bool
    let monogram: Bool
    let normalWallpaper: WallSpec?
    let chargingWallpaper: WallSpec?

    @MainActor static func capture(_ app: AppState) -> Self {
        let icons = IconStore.shared.saved
        return Self(savedAt: .now, themeID: app.theme.id, chargeStyle: app.chargeStyle,
                    launcherPicks: icons.selected, launcherStyle: icons.style,
                    hideLabels: icons.hideLabels, monogram: icons.monogram,
                    normalWallpaper: WallpaperMaker.stored(WallpaperMaker.normalKey),
                    chargingWallpaper: WallpaperMaker.stored(WallpaperMaker.chargingKey))
    }

    enum RestoreError: LocalizedError {
        case missingTheme, missingWallpaperTheme

        var errorDescription: String? {
            switch self {
            case .missingTheme: return "The saved theme is no longer in Plugd. Nothing was changed."
            case .missingWallpaperTheme: return "A saved wallpaper theme is no longer in Plugd. Nothing was changed."
            }
        }
    }

    /// Returns the number of app choices left out because their entries no longer exist.
    @MainActor func restore(_ app: AppState) throws -> Int {
        let themes = Set((ThemeLibrary.all + app.customThemes).map(\.id))
        guard themes.contains(themeID) else { throw RestoreError.missingTheme }
        guard [normalWallpaper, chargingWallpaper].compactMap({ $0 }).allSatisfy({ themes.contains($0.themeID) }) else {
            throw RestoreError.missingWallpaperTheme
        }

        let store = IconStore.shared
        let availableIDs = Set(store.allApps.map(\.id))
        var icons = store.saved
        icons.selected = launcherPicks.filter(availableIDs.contains)
        icons.style = launcherStyle
        icons.hideLabels = hideLabels
        icons.monogram = monogram

        // Do not launch Shortcuts, edit a profile, touch Photos, or run any system action.
        store.saved = icons
        app.chargeStyle = chargeStyle
        restoreWallpaper(normalWallpaper, key: WallpaperMaker.normalKey)
        restoreWallpaper(chargingWallpaper, key: WallpaperMaker.chargingKey)
        app.themeID = themeID // Existing setter refreshes compatible widgets.
        return launcherPicks.count - icons.selected.count
    }

    @MainActor private func restoreWallpaper(_ choice: WallSpec?, key: String) {
        if let choice {
            WallpaperMaker.store(choice, key: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}

struct SetupCheckpointView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.dismiss) private var dismiss
    @AppStorage("plugd.setup.checkpoint.v1") private var savedData: Data?
    @State private var confirmReplace = false
    @State private var confirmRestore = false
    @State private var result: String?

    private var saved: PlugdSetupCheckpoint? {
        savedData.flatMap { try? JSONDecoder().decode(PlugdSetupCheckpoint.self, from: $0) }
    }

    var body: some View {
        let theme = app.theme
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Save Plugd settings").font(.headline)
                        Text("Keeps your active theme, charging style, icon picks and style, and Plugd’s wallpaper choices on this install. It doesn’t save photos, theme artwork, or your iPhone’s icon and widget positions.")
                            .foregroundStyle(theme.inkSoft)
                        if let saved {
                            Text("Saved \(saved.savedAt.formatted(date: .abbreviated, time: .shortened))")
                                .font(.footnote.weight(.semibold))
                        } else if savedData != nil {
                            Text("The saved checkpoint can’t be read. You can replace it.").font(.footnote)
                        }
                        Button {
                            if savedData != nil { confirmReplace = true }
                            else { save() }
                        } label: {
                            Label(savedData == nil ? "Save checkpoint" : "Replace checkpoint", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(PrimaryButtonStyle(theme: theme))
                        .accessibilityIdentifier("plugd.checkpoint.save")
                        if saved != nil {
                            Button { confirmRestore = true } label: {
                                Label("Restore saved settings", systemImage: "arrow.uturn.backward")
                            }
                            .buttonStyle(SecondaryButtonStyle(theme: theme))
                            .accessibilityIdentifier("plugd.checkpoint.restore")
                        }
                        if let result {
                            Text(result).font(.footnote)
                                .accessibilityIdentifier("plugd.checkpoint.status")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(theme)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Keep your iPhone layout").font(.headline)
                        Text("Take screenshots of your current pages if you want a reference. Then leave those pages untouched and try widgets or launcher copies on a separate page. To make a new page, hold the Home Screen and drag an item past the last page. Choose an item you don’t need on your original page.")
                        Text("Optional: Settings → Focus lets you show only your test page when that Focus is on. Check its notification settings first. Turn off the Focus to see your usual pages again.")
                        Text("If you installed a Plugd icon pack, remove only that Plugd profile in Settings → General → VPN & Device Management. Keep your original apps installed; don’t reset your Home Screen layout.")
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .card(theme)
                }
                .padding(20)
            }
            .background(theme.c0)
            .foregroundStyle(theme.ink)
            .tint(theme.accent)
            .navigationTitle("Setup checkpoint")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .alert("Replace saved checkpoint?", isPresented: $confirmReplace) {
                Button("Replace", role: .destructive) { save() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("The previous Plugd checkpoint will be replaced with your current settings.") }
            .confirmationDialog("Restore Plugd settings?", isPresented: $confirmRestore, titleVisibility: .visible) {
                Button("Restore") { restore() }
                Button("Cancel", role: .cancel) {}
            } message: { Text("This replaces the current settings listed above. It doesn’t move or add app icons or widgets.") }
        }
        .preferredColorScheme(theme.scheme)
    }

    private func save() {
        do {
            savedData = try JSONEncoder().encode(PlugdSetupCheckpoint.capture(app))
            result = "Saved on this install."
            Haptics.success()
        } catch {
            result = "Couldn’t save a checkpoint. Any previous checkpoint is unchanged."
        }
    }

    private func restore() {
        guard let saved else { return }
        do {
            let skipped = try saved.restore(app)
            result = skipped == 0 ? "Settings restored." : "Settings restored. \(skipped) unavailable app picks were left out."
            Haptics.success()
        } catch {
            result = error.localizedDescription
        }
    }
}
