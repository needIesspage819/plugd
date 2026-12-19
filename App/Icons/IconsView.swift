import SwiftUI
import PhotosUI
import ImagePlayground

struct IconsView: View {
    @EnvironmentObject var state: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var store = IconStore.shared
    @State private var category: AppCategory? = .popular
    @State private var search = ""
    @State private var editing: CatalogApp?
    @State private var showAdd = false
    @State private var showExport = Snapshot.screen == "icons-export"
    @State private var showAppShortcuts = false
    @State private var setPick: PhotosPickerItem?
    @State private var setPhoto: IdentifiedPhoto?
    @State private var showHome = Snapshot.screen == "icons-home"

    private var theme: PlugdTheme { state.theme }
    private var style: IconStyle { store.saved.style ?? theme.iconStyle }
    private let columns = Array(repeating: GridItem(.flexible(), spacing: 14), count: 4)

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                ScreenBackground(theme: theme)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        ScreenTitle(theme: theme, title: "Icons", subtitle: subtitle)
                        preview
                        styleRow
                        optionsRow
                        searchAndFilters
                        listBar
                        grid
                        tipCard
                        Spacer(minLength: 110)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                }
                .scrollDismissesKeyboard(.immediately)
                buildBar
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { Haptics.tap(); showAdd = true } label: { Image(systemName: "plus") }
                        .accessibilityLabel("Add any app")
                }
            }
            .sheet(item: $editing) { app in IconEditSheet(app: app, store: store).environmentObject(state) }
            .sheet(isPresented: $showAdd) { AddAppSheet(store: store).environmentObject(state) }
            .sheet(isPresented: $showAppShortcuts) { ShortcutIconsSheet(theme: theme) }
            .sheet(isPresented: $showExport) { IconExportSheet(store: store).environmentObject(state) }
            .fullScreenCover(isPresented: $showHome) { IconHomePreview(store: store).environmentObject(state) }
            .sheet(item: $setPhoto) { p in PhotoSetSheet(photo: p.image, store: store, theme: theme) }
            .onChange(of: setPick) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self), let img = PhotoBank.thumbnail(data, maxSide: 1600) {
                        setPhoto = IdentifiedPhoto(image: img)
                    }
                    setPick = nil
                }
            }
        }
        .tint(theme.accent)
    }

    private var subtitle: String {
        let n = store.shortcutArtworkApps.count
        return n == 0 ? "Custom icons for Apple Shortcuts" : "\(n) selected · \(style.label) style"
    }

    /// The apps the grid shows right now (search wins over the category).
    private var visibleApps: [CatalogApp] {
        AppCatalog.filtered(store.allApps, category: search.isEmpty ? category : nil, search: search)
    }

    // A live home screen with the picked icons: 8 on the page, 4 in the dock. Tap for every page.
    private var preview: some View {
        let apps = store.shortcutArtworkApps
        let dock = Array(apps.prefix(4))
        let page = Array(apps.dropFirst(4).prefix(8))
        return Button { Haptics.tap(); showHome = true } label: {
            VStack(spacing: 14) {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 12) {
                    ForEach(page) { app in IconHomeCell(app: app, theme: theme, style: style, size: 52, store: store) }
                }
                .frame(minHeight: 150, alignment: .top)
                IconDock(apps: dock, theme: theme, style: style, size: 48, store: store)
            }
            .padding(.horizontal, 14)
            .padding(.top, 18)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity)
            .background { ThemeArt(theme: theme) }
            .overlay {
                if apps.isEmpty {
                    Text("Pick apps below to see them here")
                        .font(.system(size: 15, weight: .semibold, design: theme.fontDesign))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Capsule().fill(.black.opacity(0.45)))
                }
            }
            .overlay(alignment: .topTrailing) {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(.black.opacity(0.4)))
                    .padding(8)
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).strokeBorder(Color.white.opacity(0.12), lineWidth: 1))
            .animation(Animation.select(reduceMotion), value: style)
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("See your home screen with these icons")
    }

    // A real app's logo shows each style best (Plugd keeps its own P in every style, so it can't).
    private var sampleApp: CatalogApp { AppCatalog.all.first { $0.id == "instagram" } ?? AppCatalog.all[0] }

    private var styleRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(IconStyle.allCases.filter { $0 != .photo || theme.hasPhotos || IconPack.hasPhotos(theme) }) { s in
                    Button {
                        Haptics.select()
                        store.saved.style = (s == theme.iconStyle) ? nil : s
                    } label: {
                        VStack(spacing: 6) {
                            ThemedIcon(app: sampleApp, theme: theme, style: s, size: 52)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 52 * 0.225 + 4, style: .continuous)
                                        .strokeBorder(style == s ? theme.accent : .clear, lineWidth: 2.5)
                                        .padding(-4)
                                )
                            Text(s.label)
                                .font(.system(size: 12, weight: .semibold, design: theme.fontDesign))
                                .foregroundStyle(style == s ? theme.ink : theme.inkSoft)
                        }
                        .padding(.vertical, 4)
                        .animation(Animation.select(reduceMotion), value: style)
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityAddTraits(style == s ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
        }
    }

    private var optionsRow: some View {
        HStack(spacing: 10) {
            Chip(theme: theme, label: "Letters", symbol: "textformat", selected: store.saved.monogram) { store.saved.monogram.toggle() }
            Chip(theme: theme, label: "Hide names", symbol: "eye.slash", selected: store.saved.hideLabels) { store.saved.hideLabels.toggle() }
            Spacer()
            Menu {
                Button { Haptics.tap(.medium); showExport = true } label: {
                    Label("Advanced: web clip profile", systemImage: "safari")
                }
                .disabled(store.selectedApps.isEmpty)
                .accessibilityIdentifier("plugd.icons.advancedWebClips")
                PhotosPicker(selection: $setPick, matching: .images) {
                    Label("One photo for all icons", systemImage: "photo.stack")
                }
                if !store.photos.isEmpty {
                    Button("Remove my photo icons", role: .destructive) {
                        for id in Array(store.photos.keys) { store.setPhoto(nil, for: id) }
                    }
                }
                Button("Clear picks", role: .destructive) { Haptics.tap(); store.saved.selected.removeAll() }
            } label: {
                Image(systemName: "ellipsis.circle.fill")
                    .font(.system(size: 26))
                    .foregroundStyle(theme.ink.opacity(0.7))
                    .hitTarget()
            }
            .accessibilityLabel("More icon options")
        }
    }

    private var searchAndFilters: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(theme.inkSoft)
                TextField("Search \(store.allApps.count) apps", text: $search)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .foregroundStyle(theme.ink)
                if !search.isEmpty {
                    Button { Haptics.tap(); search = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(theme.inkSoft).hitTarget() }
                        .padding(.vertical, -12) // 44pt tap area without a taller search bar
                        .accessibilityLabel("Clear search")
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(theme.ink.opacity(0.08)))

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Chip(theme: theme, label: "All", selected: category == nil) { category = nil }
                    ForEach(AppCategory.allCases) { c in
                        if c != .custom || !store.saved.customApps.isEmpty {
                            Chip(theme: theme, label: c.rawValue, selected: category == c) { category = c }
                        }
                    }
                }
            }
        }
    }

    /// "12 of 30 picked" for the list on screen, with one tap to pick or unpick all of it.
    private var listBar: some View {
        let ids = visibleApps.map { $0.id }
        let picked = ids.filter { store.isSelected($0) }.count
        let all = !ids.isEmpty && picked == ids.count
        let name = search.isEmpty ? (category?.rawValue ?? "All apps") : "Results"
        return HStack {
            Text("\(name) · \(picked) of \(ids.count) picked")
                .font(.system(size: 14, weight: .medium, design: theme.fontDesign))
                .foregroundStyle(theme.inkSoft)
                .monospacedDigit()
            Spacer()
            Button {
                Haptics.select()
                withAnimation(Animation.select(reduceMotion)) { store.setPicked(ids, !all) }
            } label: {
                Label(all ? "Unpick all" : "Pick all", systemImage: all ? "minus.circle" : "checkmark.circle")
                    .font(.system(size: 14, weight: .semibold, design: theme.fontDesign))
                    .hitTarget()
            }
            .padding(.vertical, -12) // 44pt tap area, same row height
            .disabled(ids.isEmpty)
        }
        .padding(.horizontal, 2)
    }

    private var grid: some View {
        let apps = visibleApps
        return LazyVGrid(columns: columns, spacing: 18) {
            ForEach(apps) { app in
                let picked = store.isSelected(app.id)
                Button {
                    Haptics.select()
                    withAnimation(Animation.select(reduceMotion)) { store.toggle(app.id) }
                } label: {
                    VStack(spacing: 6) {
                        ThemedIcon(app: app, theme: theme, style: style, size: 62, custom: store.photos[app.id], monogram: store.saved.monogram)
                            .opacity(picked ? 1 : 0.55)
                            .overlay(alignment: .topTrailing) {
                                Image(systemName: picked ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(picked ? theme.accent : theme.ink.opacity(0.5))
                                    .background(Circle().fill(theme.c0).padding(2))
                                    .offset(x: 6, y: -6)
                            }
                        Text(store.label(for: app))
                            .font(.system(size: 11, weight: .medium, design: theme.fontDesign))
                            .foregroundStyle(theme.ink.opacity(picked ? 0.95 : 0.6))
                            .lineLimit(1)
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(picked ? .isSelected : [])
                .accessibilityIdentifier("plugd.icons.catalog.\(app.id)")
                .contextMenu {
                    Button { editing = app } label: { Label("Edit icon, name or link", systemImage: "slider.horizontal.3") }
                    if app.category == .custom {
                        Button(role: .destructive) { store.removeCustom(app.id) } label: { Label("Remove app", systemImage: "trash") }
                    }
                }
            }
        }
        .overlay {
            if apps.isEmpty {
                VStack(spacing: 10) {
                    Text("No app named \"\(search)\"").foregroundStyle(theme.inkSoft)
                    Button("Add it yourself") { showAdd = true }.buttonStyle(SecondaryButtonStyle(theme: theme, wide: false))
                }
                .padding(.vertical, 30)
            }
        }
    }

    private var tipCard: some View {
        HStack(alignment: .top, spacing: 12) {
            IconBadge(theme: theme, symbol: "hand.tap.fill")
            Text("Use an Open App shortcut for an icon that goes right to the app, not Safari. Press and hold an icon to edit its artwork.")
                .font(.system(size: 14, design: theme.fontDesign))
                .foregroundStyle(theme.inkSoft)
        }
        .card(theme)
    }

    private var buildBar: some View {
        Button {
            Haptics.tap(.medium)
            showAppShortcuts = true
        } label: {
            Label(store.shortcutArtworkApps.isEmpty ? "Choose an app first" : "Set up app shortcuts", systemImage: "square.stack.3d.up.fill")
                .contentTransition(.numericText())
        }
        .buttonStyle(PrimaryButtonStyle(theme: theme))
        .disabled(store.shortcutArtworkApps.isEmpty)
        .accessibilityIdentifier("plugd.icons.appShortcut")
        .padding(.horizontal, 20)
        .padding(.bottom, 10)
    }
}

// MARK: - Export

enum IconProfileHelp {
    static func count(_ n: Int) -> String { n == 1 ? "1 launcher" : "\(n) launchers" }
    static let finishSetup = "Within 8 minutes, open Settings > Profile Downloaded, tap Install, and follow the prompts. If Profile Downloaded is missing, reopen the download."
    static let removePack = "To remove an icon pack, open Settings > General > VPN & Device Management, choose only “Plugd · [theme] icons”, then tap Remove Profile. Your original apps stay installed."
}

struct IconExportSheet: View {
    @EnvironmentObject var state: AppState
    @ObservedObject var store: IconStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var fileURL: URL?
    @State private var pack: Data?
    @State private var building = false
    @State private var fullScreen = false
    @State private var error: String?
    @State private var showShortcutIcons = false
    @State private var showWidgets = false

    private var theme: PlugdTheme { state.theme }

    var body: some View {
        NavigationStack {
            ZStack {
                ScreenBackground(theme: theme)
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        ScreenTitle(theme: theme, title: "Review launchers", subtitle: "\(IconProfileHelp.count(store.selectedApps.count)) selected · \(theme.name)")
                        Text("Your real app icons stay where they are. These extra launchers can open Safari or ask before opening the app.")
                            .font(.subheadline)
                            .foregroundStyle(theme.ink)

                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 6), spacing: 10) {
                            ForEach(store.selectedApps.prefix(30)) { app in
                                ThemedIcon(app: app, theme: theme, style: store.saved.style ?? theme.iconStyle, size: 44, custom: store.photos[app.id], monogram: store.saved.monogram)
                            }
                        }
                        .card(theme)

                        if store.selectedApps.count > 30 {
                            DisclosureGroup("See all selected apps (\(store.selectedApps.count))") {
                                Text(store.selectedApps.map { store.label(for: $0) }.joined(separator: ", "))
                                    .font(.footnote)
                            }
                        }

                        VStack(alignment: .leading, spacing: 14) {
                            step(1, "If you want these extra launchers, download the profile below. Allow the download when asked.")
                            step(2, IconProfileHelp.finishSetup)
                            step(3, IconProfileHelp.removePack)
                        }
                        .card(theme)

                        Toggle(isOn: $fullScreen) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Full-screen links (beta)").foregroundStyle(theme.ink)
                                Text("Hides browser controls for web links. Turn it off if an icon stops opening its app.").font(.footnote).foregroundStyle(theme.inkSoft)
                            }
                        }
                        .tint(theme.accent)
                        .card(theme)

                        if let error {
                            Text(error).font(.footnote).foregroundStyle(.red)
                        }

                        Button {
                            install()
                        } label: {
                            Label(building ? "Preparing…" : "Download profile · \(IconProfileHelp.count(store.selectedApps.count))", systemImage: "safari.fill")
                        }
                        .buttonStyle(PrimaryButtonStyle(theme: theme))
                        .disabled(building || pack == nil || store.selectedApps.isEmpty)

                        if !store.selectedApps.isEmpty {
                            Button("Clear picks and choose again") {
                                store.saved.selected.removeAll()
                                dismiss()
                            }
                            .buttonStyle(SecondaryButtonStyle(theme: theme))
                        }
                        if let fileURL {
                            ShareLink(item: fileURL) {
                                Label("Save or AirDrop the profile", systemImage: "square.and.arrow.up")
                            }
                            .buttonStyle(SecondaryButtonStyle(theme: theme))
                        }

                        if !store.missingApps.isEmpty {
                            Text("Skipped \(store.missingApps.count) unavailable launch links.")
                                .font(.footnote).foregroundStyle(theme.inkSoft)
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("Hate the \"Open this app?\" box?").font(.headline).foregroundStyle(theme.ink)
                            Text("Some profile icons ask before opening their app. You can use a Shortcut instead, one icon at a time.")
                                .font(.footnote).foregroundStyle(theme.inkSoft)
                            Button { showShortcutIcons = true } label: { Label("Make Shortcut icons", systemImage: "app.badge.checkmark") }
                                .buttonStyle(SecondaryButtonStyle(theme: theme))
                            Button { showWidgets = true } label: { Label("How to add the widgets", systemImage: "square.grid.2x2") }
                                .buttonStyle(SecondaryButtonStyle(theme: theme))
                        }
                        .card(theme)

                        Text("Installing another profile can add another set of launchers.")
                            .font(.footnote)
                            .foregroundStyle(theme.inkSoft)
                    }
                    .padding(20)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } }
            }
        }
        .tint(theme.accent)
        .presentationDragIndicator(.visible)
        .onAppear { if pack == nil { prepare() } }
        .onChange(of: fullScreen) { _, _ in Haptics.tap(); pack = nil; fileURL = nil; prepare() }
        .sheet(isPresented: $showShortcutIcons) { ShortcutIconsSheet(theme: theme) }
        .sheet(isPresented: $showWidgets) { WidgetGuideSheet(theme: theme) }
    }

    private func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text("\(n)")
                .font(.system(size: 14, weight: .bold, design: .rounded))
                .foregroundStyle(theme.onAccent)
                .frame(width: 26, height: 26)
                .background(Circle().fill(theme.accent))
            Text(text)
                .font(.system(size: 15, design: theme.fontDesign))
                .foregroundStyle(theme.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Builds the pack once (Install stays disabled meanwhile); flipping the switch builds it again.
    private func prepare() {
        guard !building, !Snapshot.isOn, !store.selectedApps.isEmpty else { return }
        building = true
        let full = fullScreen
        Task {
            let data = await IconPackBuilder.build(apps: store.selectedApps, theme: theme, store: store, fullScreen: full)
            building = false
            guard full == fullScreen else { prepare(); return }  // switch flipped while building
            pack = data
            if data == nil { error = "Couldn’t prepare the selected launchers. Close this sheet and try again." }
            fileURL = data.flatMap { IconPackBuilder.saveToTemp($0, themeName: theme.name) }
        }
    }

    private func install() {
        error = nil
        Haptics.tap(.medium)
        if ProfileServer.isSimulator {
            error = ProfileServer.simulatorNote
            return
        }
        guard !store.selectedApps.isEmpty, let data = pack else {
            error = "Couldn't build the icons. Pick at least one app."
            return
        }
        let retry = fileURL == nil ? "Try again." : "Try again, or save the profile."
        building = true
        Task {
            guard let url = await ProfileServer.shared.serve(data) else {
                building = false
                error = "Couldn't start the download. " + retry
                return
            }
            openURL(url) { opened in
                building = false
                if !opened {
                    error = "Your browser didn’t open the download. " + retry
                }
            }
        }
    }
}

// MARK: - Edit one icon

private enum IconArtworkDraft {
    case unchanged
    case replace(UIImage)
    case remove
}

/// Apple supplies the image editor. Plugd changes only the user's artwork draft.
private struct GenerateIconArtwork: View {
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    let appName: String
    let themeName: String
    let useArtwork: (UIImage) -> Void
    @State private var isPresented = false
    @State private var prompt = ""
    @State private var failed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if supportsImagePlayground {
                Button {
                    failed = false
                    let subject = appName.trimmingCharacters(in: .whitespacesAndNewlines)
                    prompt = "Square app icon for \(String((subject.isEmpty ? "an app" : subject).prefix(60))), in a \(String(themeName.prefix(60))) palette. One centered, recognizable symbol. Bold contrast. No lettering or borders."
                    isPresented = true
                } label: {
                    Label("Generate artwork", systemImage: "sparkles")
                }
                .accessibilityIdentifier("plugd.icons.generateArtwork")
                .nativeThemeImageSheet(isPresented: $isPresented, prompt: prompt) { outcome in
                    switch outcome {
                    case .generated(let image): useArtwork(image)
                    case .cancelled: break
                    case .failed: failed = true
                    }
                }
                if failed {
                    Text("Couldn’t load that image. Try again or choose a photo.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            } else {
                Text("Image Playground is unavailable. You can still use a photo or symbol.")
                    .font(.footnote).foregroundStyle(.secondary)
                    .accessibilityIdentifier("plugd.icons.generationUnavailable")
            }
        }
    }
}

struct IconEditSheet: View {
    @EnvironmentObject var state: AppState
    let app: CatalogApp
    @ObservedObject var store: IconStore
    @Environment(\.dismiss) private var dismiss
    @State private var label = ""
    @State private var link = ""
    @State private var pick: PhotosPickerItem?
    @State private var testResult: String?
    @State private var makerPhoto: IdentifiedPhoto?
    @State private var artworkDraft: IconArtworkDraft = .unchanged
    @State private var didLoad = false
    @State private var photoError = false
    @State private var artworkSaveError = false

    private var theme: PlugdTheme { state.theme }
    private var style: IconStyle { store.saved.style ?? theme.iconStyle }
    private var artwork: UIImage? {
        switch artworkDraft {
        case .unchanged: return store.photos[app.id]
        case .replace(let image): return image
        case .remove: return nil
        }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(spacing: 8) {
                        ThemedIcon(app: app, theme: theme, style: style, size: 96, custom: artwork, monogram: store.saved.monogram)
                            .shadow(color: .black.opacity(0.25), radius: 12, y: 6)
                        Text(label.trimmingCharacters(in: .whitespaces).isEmpty ? app.name : label)
                            .font(.system(size: 14, weight: .medium, design: theme.fontDesign))
                            .foregroundStyle(theme.ink)
                            .lineLimit(1)
                            .opacity(store.saved.hideLabels ? 0.35 : 1)
                    }
                    .frame(maxWidth: .infinity)
                    .listRowBackground(Color.clear)
                }
                Section("Name under the icon") {
                    TextField(app.name, text: $label)
                }
                Section {
                    TextField("app://", text: $link)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    Button("Test this link") { test() }
                    if let testResult { Text(testResult).font(.footnote).foregroundStyle(.secondary) }
                } header: {
                    Text("Link it opens")
                } footer: {
                    Text("Most apps open with a short link like spotify://. A website link works too.")
                }
                Section {
                    GenerateIconArtwork(appName: label.isEmpty ? app.name : label, themeName: theme.name) { image in
                        artworkDraft = .replace(image)
                        photoError = false
                    }
                    .disabled(pick != nil)
                    PhotosPicker(selection: $pick, matching: .images) {
                        Label("Make icon from my photo", systemImage: "wand.and.stars")
                    }
                    if artworkSaveError {
                        Text("Couldn’t save that artwork. Check available storage, then try again.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if photoError {
                        Text("Couldn’t load that photo. Try another one.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if artwork != nil {
                        Button("Use theme icon again", role: .destructive) { Haptics.select(); artworkDraft = .remove }
                    }
                } header: {
                    Text("Artwork")
                } footer: {
                    Text("This changes the picture, not the app or link it opens.")
                }
                Section {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 12) {
                        Button { useGlyph(nil) } label: {
                            Text(app.initial)
                                .font(.system(size: 20, weight: .bold, design: theme.fontDesign))
                                .frame(width: 42, height: 42)
                                .background(RoundedRectangle(cornerRadius: 10).fill(theme.ink.opacity(0.08)))
                                .hitTarget()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("First letter")
                        ForEach(iconSymbols, id: \.self) { sym in
                            Button { useGlyph(sym) } label: {
                                Image(systemName: sym)
                                    .font(.system(size: 20))
                                    .frame(width: 42, height: 42)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(theme.ink.opacity(0.08)))
                                    .hitTarget()
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 6)
                } header: {
                    Text("Logo")
                } footer: {
                    Text("Swaps the logo for a letter or symbol, drawn in your \(style.label) style.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(ScreenBackground(theme: theme))
            .navigationTitle(app.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }.fontWeight(.semibold).disabled(pick != nil)
                }
            }
            .onAppear {
                guard !didLoad else { return }
                didLoad = true
                label = store.label(for: app)
                link = store.url(for: app)
            }
            .task(id: pick) {
                guard let item = pick else { return }
                photoError = false
                let data = try? await item.loadTransferable(type: Data.self)
                guard !Task.isCancelled, pick == item else { return }
                if let data, let img = PhotoBank.thumbnail(data, maxSide: 1600) {
                    makerPhoto = IdentifiedPhoto(image: img)
                } else {
                    photoError = true
                }
                pick = nil
            }
            .sheet(item: $makerPhoto) { p in
                IconMakerSheet(photo: p.image, app: app, theme: theme) { artworkDraft = .replace($0) }
            }
        }
        .tint(theme.accent)
        .preferredColorScheme(theme.scheme)
    }

    /// Draws the icon in the current style with a letter (nil) or a symbol in place of the logo, and keeps it as this app's picture.
    @MainActor private func useGlyph(_ symbol: String?) {
        var g = app
        g.id = "glyph-" + app.id   // an id with no prebuilt pack art or logo, so the symbol is drawn
        if let symbol { g.symbol = symbol }
        let r = ImageRenderer(content: ThemedIcon(app: g, theme: theme, style: style, size: 512, rounded: false, monogram: symbol == nil))
        r.scale = 1
        guard let img = r.uiImage else { return }
        Haptics.select()
        artworkDraft = .replace(img)
    }

    private func test() {
        guard let url = URL(string: link.trimmingCharacters(in: .whitespaces)) else {
            testResult = "That link isn't valid."
            return
        }
        UIApplication.shared.open(url) { ok in
            testResult = ok ? "It opened. This link works." : "Nothing opened. The app may not be installed, or the link is wrong."
        }
    }

    private func save() {
        let l = label.trimmingCharacters(in: .whitespaces)
        let u = link.trimmingCharacters(in: .whitespaces)
        let artworkSaved: Bool
        switch artworkDraft {
        case .unchanged: artworkSaved = true
        case .replace(let image): artworkSaved = store.setPhoto(image, for: app.id)
        case .remove: artworkSaved = store.setPhoto(nil, for: app.id)
        }
        guard artworkSaved else { artworkSaveError = true; return }
        store.saved.labelOverrides[app.id] = (l.isEmpty || l == app.name) ? nil : l
        store.saved.urlOverrides[app.id] = (u.isEmpty || u == app.url) ? nil : u
        if !store.isSelected(app.id) { store.toggle(app.id) }
        Haptics.success()
        dismiss()
    }
}

/// Symbols you can put on an icon yourself.
let iconSymbols = ["app.fill", "star.fill", "heart.fill", "bolt.fill", "flame.fill", "leaf.fill", "moon.fill", "sun.max.fill",
                   "gamecontroller.fill", "music.note", "camera.fill", "cart.fill", "book.fill", "globe", "briefcase.fill", "sparkles",
                   "paperplane.fill", "bubble.left.fill", "film.fill", "dumbbell.fill", "car.fill", "house.fill", "creditcard.fill", "link"]

// MARK: - Add any app

struct AddAppSheet: View {
    @EnvironmentObject var state: AppState
    @ObservedObject var store: IconStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var link = ""
    @State private var symbol = "app.fill"
    @State private var artwork: UIImage?
    @State private var pick: PhotosPickerItem?
    @State private var photoError = false
    @State private var artworkSaveError = false

    private let symbols = iconSymbols

    private var theme: PlugdTheme { state.theme }
    private var preview: CatalogApp {
        CatalogApp(id: "preview", name: name.isEmpty ? "App" : name, url: link, symbol: symbol, category: .custom, brandHex: "888888")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Spacer()
                        ThemedIcon(app: preview, theme: theme, style: store.saved.style ?? theme.iconStyle, size: 88, custom: artwork)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                }
                Section("App") {
                    TextField("Name", text: $name)
                    TextField("Link, like myapp:// or https://", text: $link)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section("Artwork") {
                    GenerateIconArtwork(appName: name, themeName: theme.name) { image in
                        artwork = image
                        photoError = false
                    }
                    .disabled(pick != nil)
                    PhotosPicker(selection: $pick, matching: .images) {
                        Label("Choose a photo", systemImage: "photo")
                    }
                    if artworkSaveError {
                        Text("Couldn’t save that artwork. Check available storage, then try again.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if photoError {
                        Text("Couldn’t load that photo. Try another one.").font(.footnote).foregroundStyle(.secondary)
                    }
                    if artwork != nil {
                        Button("Remove artwork", role: .destructive) { artwork = nil; photoError = false }
                    }
                }
                Section("Symbol") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 6), spacing: 14) {
                        ForEach(symbols, id: \.self) { s in
                            Button { Haptics.select(); symbol = s; artwork = nil } label: {
                                Image(systemName: s)
                                    .font(.system(size: 20))
                                    .frame(width: 42, height: 42)
                                    .background(RoundedRectangle(cornerRadius: 10).fill(symbol == s ? theme.accent.opacity(0.3) : Color.clear))
                                    .hitTarget()
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(symbol == s ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }
                Section {
                    Text("Tip: search the app's name plus \"URL scheme\" to find its link. Any website link works too.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            .scrollContentBackground(.hidden)
            .background(ScreenBackground(theme: theme))
            .navigationTitle("Add an app")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Add") {
                        let added = store.addCustom(name: name.trimmingCharacters(in: .whitespaces), url: link.trimmingCharacters(in: .whitespaces), symbol: symbol)
                        if let artwork, !store.setPhoto(artwork, for: added.id) {
                            store.removeCustom(added.id)
                            artworkSaveError = true
                            return
                        }
                        Haptics.success()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(pick != nil || link.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .task(id: pick) {
                guard let item = pick else { return }
                let data = try? await item.loadTransferable(type: Data.self)
                guard !Task.isCancelled, pick == item else { return }
                if let data, let image = PhotoBank.thumbnail(data, maxSide: 1600) {
                    artwork = image
                    photoError = false
                } else {
                    photoError = true
                }
                pick = nil
            }
        }
        .tint(theme.accent)
        .preferredColorScheme(theme.scheme)
    }
}

// MARK: - Home screen preview

/// One app on the preview home screen: the icon and, unless names are hidden, its label.
struct IconHomeCell: View {
    let app: CatalogApp
    let theme: PlugdTheme
    let style: IconStyle
    let size: CGFloat
    @ObservedObject var store: IconStore

    var body: some View {
        VStack(spacing: size * 0.1) {
            ThemedIcon(app: app, theme: theme, style: style, size: size, custom: store.photos[app.id], monogram: store.saved.monogram)
                .shadow(color: .black.opacity(0.25), radius: size * 0.06, y: size * 0.03)
            Text(store.label(for: app))
                .font(.system(size: max(9, size * 0.2), weight: .medium))
                .foregroundStyle(.white)
                .shadow(color: .black.opacity(0.8), radius: 1.5, y: 0.5)
                .lineLimit(1)
                .frame(maxWidth: size * 1.3)
                .opacity(store.saved.hideLabels ? 0 : 1)   // keeps the row height, like iOS with blank names
        }
    }
}

/// The glass dock with up to four icons.
struct IconDock: View {
    let apps: [CatalogApp]
    let theme: PlugdTheme
    let style: IconStyle
    let size: CGFloat
    @ObservedObject var store: IconStore

    var body: some View {
        HStack(spacing: 0) {
            ForEach(apps) { app in
                ThemedIcon(app: app, theme: theme, style: style, size: size, custom: store.photos[app.id], monogram: store.saved.monogram)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, size * 0.2)
        .padding(.horizontal, size * 0.1)
        .frame(maxWidth: .infinity, minHeight: size * 1.4)
        .background(RoundedRectangle(cornerRadius: size * 0.6, style: .continuous).fill(.ultraThinMaterial).opacity(0.85))
    }
}

/// Full-screen home screen with every picked icon, 24 to a page, the first four in the dock.
struct IconHomePreview: View {
    @EnvironmentObject var state: AppState
    @ObservedObject var store: IconStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let theme = state.theme
        let style = store.saved.style ?? theme.iconStyle
        let apps = store.shortcutArtworkApps
        let dock = Array(apps.prefix(4))
        let rest = Array(apps.dropFirst(4))
        let pages: [[CatalogApp]] = stride(from: 0, to: max(rest.count, 1), by: 24).map { Array(rest[$0..<min($0 + 24, rest.count)]) }
        GeometryReader { g in
            let icon = min(64, (g.size.width - 48) / 4 * 0.74)
            ZStack {
                ThemeArt(theme: theme).ignoresSafeArea()
                VStack(spacing: 10) {
                    TabView {
                        ForEach(pages.indices, id: \.self) { i in
                            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: icon * 0.42) {
                                ForEach(pages[i]) { app in IconHomeCell(app: app, theme: theme, style: style, size: icon, store: store) }
                            }
                            .padding(.horizontal, 20)
                            .padding(.top, 64)
                            .frame(maxHeight: .infinity, alignment: .top)
                        }
                    }
                    .tabViewStyle(.page(indexDisplayMode: pages.count > 1 ? .always : .never))
                    IconDock(apps: dock, theme: theme, style: style, size: icon, store: store)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                }
                VStack {
                    HStack {
                        Text("\(apps.count) icons · \(pages.count) page\(pages.count == 1 ? "" : "s")")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(.ultraThinMaterial, in: Capsule())
                        Spacer()
                        Button { dismiss() } label: {
                            Image(systemName: "xmark").font(.system(size: 16, weight: .bold)).foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(.ultraThinMaterial, in: Circle())
                                .hitTarget()
                        }
                        .accessibilityLabel("Close")
                    }
                    .padding(.horizontal, 20)
                    Spacer()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
