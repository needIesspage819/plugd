import SwiftUI
import UIKit
import PhotosUI
import ImagePlayground

/// Create is an image-to-theme workspace. A system generation or Photo Library selection
/// produces a draft; only the final Apply button persists it and changes the active theme.
struct CreateView: View {
    @EnvironmentObject private var app: AppState
    @Environment(\.supportsImagePlayground) private var supportsImagePlayground
    @Environment(\.dynamicTypeSize) private var typeSize
    @FocusState private var promptFocused: Bool
    @State private var prompt = ""
    @State private var sentPrompt = ""
    @State private var showArt = false
    @State private var photo: PhotosPickerItem?
    @State private var importing = false
    @State private var draft: Draft?
    @State private var cropTarget: Draft?
    @State private var applied: PlugdTheme?
    @State private var savedDraftID: UUID?
    @State private var name = ""
    @State private var note: String?

    private let ideas: [Idea] = [
        Idea(title: "After the rain", icon: "moon.stars.fill",
             colors: ["362B61", "B596F4"],
             prompt: "A quiet city street after midnight rain, reflected lavender signs, ink-blue sky, open space near the top. Illustrated, no text."),
        Idea(title: "Matcha glaze", icon: "leaf.fill",
             colors: ["236651", "B8E5AD"],
             prompt: "Layers of rippled jade and cream ceramic glaze, soft morning light, finely detailed, minimal abstract composition, no text."),
        Idea(title: "Soft orbit", icon: "sparkle",
             colors: ["5F376B", "F3A8A0"],
             prompt: "A small peach moon above hazy violet clouds, smooth paper textures, spacious vertical composition, no text.")
    ]

    private struct Idea: Identifiable {
        let title: String
        let icon: String
        let colors: [String]
        let prompt: String
        var id: String { title }
    }

    private struct Draft: Identifiable {
        let id = UUID()
        let direction: String?
        let image: UIImage
        var wallpaper: UIImage
        var stats: PhotoPalette.Stats
        var cropZoom: CGFloat = 1
        var cropPan: CGSize = .zero
    }

    private var promptText: String { String(prompt.trimmingCharacters(in: .whitespacesAndNewlines).prefix(500)) }
    private var panel: Color { Color(hex: "131319") }
    private var accent: Color { Color(hex: "DBCAFF") }
    private var busy: Bool { showArt || importing }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if let draft {
                        result(draft)
                    } else {
                        introduction
                        suggestions
                    }
                    if let note {
                        Text(note)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.76))
                            .accessibilityIdentifier("plugd.create.status")
                    }
                }
                .padding(.horizontal, 22)
                .padding(.top, 22)
                .padding(.bottom, 16)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .background(backdrop)
            .safeAreaInset(edge: .bottom, spacing: 0) { composer }
            .navigationTitle("Create")
            .navigationBarTitleDisplayMode(.inline)
            .nativeThemeImageSheet(isPresented: $showArt, prompt: sentPrompt, format: .wallpaper) { outcome in receiveArt(outcome) }
            .task(id: photo) {
                if let photo { await importPhoto(photo) }
            }
            .sheet(item: $applied) { theme in ApplyAllSheet(theme: theme).environmentObject(app) }
            .sheet(item: $cropTarget) { old in
                CreateWallpaperCrop(image: old.image, theme: app.theme, zoom: old.cropZoom, pan: old.cropPan) { zoom, pan in
                    guard var current = draft, current.id == old.id, savedDraftID != old.id else { return }
                    current.cropZoom = zoom
                    current.cropPan = pan
                    current.wallpaper = PhotoCrop.crop(current.image, aspect: PhotoThemeMaker.phoneAspect, zoom: zoom, pan: pan)
                    current.stats = PhotoPalette.stats(wall: current.wallpaper, others: [current.image])
                    draft = current
                }
            }
        }
        .preferredColorScheme(.dark)
        .fontDesign(.default)
    }

    private var backdrop: some View {
        ZStack(alignment: .top) {
            Color(hex: "0A0A10")
            RadialGradient(colors: [Color(hex: "9F7BC4").opacity(0.21), .clear],
                           center: .topTrailing, startRadius: 0, endRadius: 370)
            RadialGradient(colors: [Color(hex: "697BCC").opacity(0.12), .clear],
                           center: .leading, startRadius: 0, endRadius: 330)
        }
        .ignoresSafeArea()
    }

    private var introduction: some View {
        VStack(spacing: 12) {
            Label("THEME STUDIO", systemImage: "sparkle")
                .font(.caption.weight(.semibold))
                .tracking(2)
                .foregroundStyle(accent)
            Text("How should your phone feel?")
                .font(.largeTitle.weight(.semibold))
                .foregroundStyle(.white)
                .accessibilityAddTraits(.isHeader)
            Text("Describe a look. Preview its wallpaper and colors before you apply it in Plugd.")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 16)
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Start with an idea").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
            ForEach(ideas) { idea in
                Button {
                    Haptics.select()
                    prompt = idea.prompt
                    note = nil
                    promptFocused = true
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: idea.icon)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Color(hex: idea.colors[1]))
                            .frame(width: 38, height: 38)
                            .background(Color(hex: idea.colors[0]), in: RoundedRectangle(cornerRadius: 12))
                            .accessibilityHidden(true)
                        Text(idea.title).font(.subheadline.weight(.medium)).foregroundStyle(.white)
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.left").font(.footnote.weight(.semibold))
                            .foregroundStyle(.white.opacity(0.45))
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 19))
                    .contentShape(RoundedRectangle(cornerRadius: 19))
                }
                .buttonStyle(PressStyle())
                .accessibilityHint("Fills in a theme prompt for you to edit.")
                .disabled(busy || !supportsImagePlayground)
            }
        }
    }

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .bottom, spacing: 11) {
                PhotosPicker(selection: $photo, matching: .images) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(.white.opacity(0.84))
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Use a photo")
                .accessibilityIdentifier("plugd.create.photo")
                .disabled(busy)
                TextField("Describe a theme", text: $prompt, axis: .vertical)
                    .font(.body)
                    .foregroundStyle(.white)
                    .lineLimit(1...4)
                    .padding(.vertical, 11)
                    .focused($promptFocused)
                    .accessibilityIdentifier("plugd.create.prompt")
                    .disabled(busy || !supportsImagePlayground)
                    .onChange(of: prompt) { _, value in
                        if value.count > 500 { prompt = String(value.prefix(500)) }
                    }
                Button(action: startArt) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(canGenerate ? Color(hex: "151121") : .white.opacity(0.38))
                        .frame(width: 44, height: 44)
                        .background(canGenerate ? accent : .white.opacity(0.1), in: Circle())
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Open Image Playground")
                .accessibilityIdentifier("plugd.create.generate")
                .disabled(!canGenerate)
            }
            .padding(6)
            .background(panel, in: RoundedRectangle(cornerRadius: 28))
            .overlay {
                RoundedRectangle(cornerRadius: 28).strokeBorder(
                    LinearGradient(colors: [accent.opacity(0.54), .white.opacity(0.10), Color(hex: "8495EC").opacity(0.40)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                    .allowsHitTesting(false)
            }
            Text(availability)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.70))
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("plugd.create.availability")
                .padding(.leading, 10)
        }
        .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 5)
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    private var canGenerate: Bool { supportsImagePlayground && !promptText.isEmpty && !busy }

    private var availability: String {
        if importing { return "Reading your photo…" }
        if supportsImagePlayground {
            return "Uses Apple Image Playground. You’ll choose an image there."
        }
        return "Image Playground isn’t available here. Tap the photo button to make a theme from a picture."
    }

    private func result(_ draft: Draft) -> some View {
        let colors = PhotoPalette.colors(draft.stats, dark: !draft.stats.prefersLight)
        let alreadySaved = savedDraftID == draft.id
        let artLayout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 16))
        return VStack(alignment: .leading, spacing: 14) {
            if let direction = draft.direction {
                Text(direction)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.90))
                    .padding(13)
                    .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 19))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            Text("Theme preview").font(.title2.weight(.semibold)).accessibilityAddTraits(.isHeader)
            artLayout {
                Image(uiImage: draft.wallpaper)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 209)
                    .clipShape(RoundedRectangle(cornerRadius: 19))
                    .accessibilityLabel("Wallpaper crop preview")
                VStack(alignment: .leading, spacing: 10) {
                    Text("Wallpaper + palette").font(.subheadline.weight(.semibold))
                    HStack(spacing: 5) {
                        ForEach(Array(colors.palette.enumerated()), id: \.offset) { item in
                            Circle()
                                .fill(Color(hex: item.element))
                                .frame(width: 20, height: 20)
                                .overlay(Circle().strokeBorder(.white.opacity(0.24)))
                        }
                    }
                    .accessibilityHidden(true)
                    Text("Plugd uses these colors in compatible widgets and its charging screen. Your existing app icons stay put.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.72))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            if !alreadySaved {
                Button { cropTarget = draft } label: {
                    Label("Adjust wallpaper crop", systemImage: "crop")
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("plugd.create.crop")
            }
            TextField("Theme name", text: $name)
                .textFieldStyle(.roundedBorder)
                .accessibilityIdentifier("plugd.create.name")
                .disabled(alreadySaved)
                .onChange(of: name) { _, value in
                    if value.count > 44 { name = String(value.prefix(44)) }
                }
            Button {
                apply(draft)
            } label: {
                Label(alreadySaved ? "Saved in Themes" : "Use this theme", systemImage: "checkmark")
                    .font(.headline)
                    .foregroundStyle(Color(hex: "151121"))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(accent.opacity(alreadySaved ? 0.62 : 1), in: Capsule())
            }
            .buttonStyle(PressStyle())
            .disabled(alreadySaved || busy)
            .accessibilityIdentifier("plugd.create.apply")
        }
        .foregroundStyle(.white)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("plugd.create.preview")
    }

    private func startArt() {
        guard canGenerate else { return }
        promptFocused = false
        sentPrompt = promptText
        note = nil
        Haptics.tap()
        showArt = true
    }

    @MainActor private func receiveArt(_ outcome: NativeThemeImage.Outcome) {
        switch outcome {
        case .generated(let image):
            prepare(image, direction: sentPrompt)
        case .cancelled:
            note = "Image Playground closed without choosing an image."
        case .failed:
            note = "Couldn’t read that image. Try again or pick a photo."
        }
    }

    @MainActor private func importPhoto(_ item: PhotosPickerItem) async {
        importing = true
        defer {
            if photo == item { importing = false; photo = nil }
        }
        note = nil
        do {
            let data = try await item.loadTransferable(type: Data.self)
            guard !Task.isCancelled, photo == item else { return }
            guard let data, let image = PhotoBank.thumbnail(data, maxSide: 1600) else {
                note = "Couldn’t read that photo. Try another picture."
                return
            }
            promptFocused = false
            prepare(image, direction: nil)
        } catch {
            guard !Task.isCancelled, photo == item else { return }
            note = "Couldn’t load that photo. If it’s in iCloud, wait for it to download and try again."
        }
    }

    @MainActor private func prepare(_ image: UIImage, direction: String?) {
        let wall = PhotoCrop.crop(image, aspect: PhotoThemeMaker.phoneAspect, zoom: 1, pan: .zero)
        draft = Draft(direction: direction, image: image, wallpaper: wall,
                      stats: PhotoPalette.stats(wall: wall, others: [image]))
        name = ideas.first(where: { $0.prompt == direction })?.title ?? "New look"
        note = nil
        Haptics.success()
    }

    @MainActor private func apply(_ draft: Draft) {
        guard savedDraftID != draft.id else { return }
        let id = "create-\(draft.id.uuidString.lowercased())"
        guard let wallpaper = PhotoBank.save(draft.wallpaper, name: "\(id).jpg") else {
            note = "Couldn’t save the wallpaper. Your current theme is unchanged."
            return
        }
        guard let widget = PhotoBank.save(draft.image, name: "\(id)_w1.jpg") else {
            PhotoBank.delete([wallpaper])
            note = "Couldn’t save the widget art. Your current theme is unchanged."
            return
        }
        let dark = !draft.stats.prefersLight
        let title = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let icons = PhotoPalette.suggestedIcon(draft.stats, dark: dark, photos: 1)
        var theme = PhotoThemeMaker.theme(id: id, name: title.isEmpty ? "New look" : title,
                                         names: [wallpaper, widget], icon: icons, stats: draft.stats, dark: dark)
        theme.vibe = draft.direction == nil ? "Made from your picture" : "Created with Image Playground"
        theme.tags = draft.direction == nil ? ["Mine", "Photo"] : ["Mine", "Image Playground"]
        app.saveCustomTheme(theme)
        app.apply(theme, withChargeStyle: false)
        savedDraftID = draft.id
        applied = theme
        Haptics.success()
    }
}

/// Work on a scratch crop; Cancel never overwrites the theme draft.
private struct CreateWallpaperCrop: View {
    @Environment(\.dismiss) private var dismiss
    let image: UIImage
    let theme: PlugdTheme
    @State var zoom: CGFloat
    @State var pan: CGSize
    let commit: (CGFloat, CGSize) -> Void

    var body: some View {
        let aspect = PhotoThemeMaker.phoneAspect
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    WallCropper(image: image, aspect: aspect, theme: theme, zoom: $zoom, pan: $pan, onCommit: {})
                        .frame(width: 180, height: 180 / aspect)
                        .accessibilityLabel("Wallpaper with Lock Screen preview")
                    Text("Drag to reposition, pinch to zoom, or double-tap to reset.")
                        .font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Button("Reset framing") { zoom = 1; pan = .zero }
                        .buttonStyle(.bordered)
                }
                .padding()
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("Wall framing")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Use crop") { commit(zoom, pan); dismiss() }
                }
            }
        }
    }
}
