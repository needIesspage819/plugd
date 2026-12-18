import SwiftUI
import UIKit

/// Ways to turn one of your photos into an app icon.
enum IconMakerLook: String, CaseIterable, Identifiable {
    case photo, logo, cutout, badge, duo
    var id: String { rawValue }
    var title: String {
        switch self {
        case .photo: "Photo"
        case .logo: "Photo + logo"
        case .cutout: "Cutout"
        case .badge: "Logo badge"
        case .duo: "Two-tone"
        }
    }
}

/// One finished icon face, drawn from a photo, the app's real logo and the theme.
struct IconMakerFace: View {
    let look: IconMakerLook
    let photo: UIImage
    let cutout: UIImage?
    let app: CatalogApp
    let theme: PlugdTheme
    var side: CGFloat = 512

    var body: some View {
        ZStack {
            switch look {
            case .photo:
                fill(photo)
            case .logo:
                fill(photo)
                LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                glyph.frame(width: side * 0.46, height: side * 0.46)
                    .shadow(color: .black.opacity(0.55), radius: side * 0.03, y: side * 0.012)
            case .cutout:
                // Real backdrop: the theme's subject photo (never the wallpaper), soft and dimmed, lit from behind.
                fill(theme.widgetPhoto(0) ?? photo).blur(radius: side * 0.035)
                LinearGradient(colors: [.black.opacity(0.15), .black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [theme.accent.opacity(0.45), .clear], center: UnitPoint(x: 0.5, y: 0.42),
                               startRadius: 0, endRadius: side * 0.5)
                if let cutout {
                    Ellipse().fill(.black.opacity(0.55))
                        .frame(width: side * 0.6, height: side * 0.09).blur(radius: side * 0.03)
                        .offset(y: side * 0.36)
                    Image(uiImage: cutout).resizable().scaledToFit()
                        .frame(width: side * 0.82, height: side * 0.82)
                        .shadow(color: .black.opacity(0.55), radius: side * 0.03, y: side * 0.025)
                        .offset(y: -side * 0.02)
                } else {
                    fill(photo).frame(width: side * 0.7, height: side * 0.7).clipShape(Circle())
                }
            case .badge:
                fill(photo)
                Circle().fill(.ultraThinMaterial)
                    .overlay(glyph.padding(side * 0.045))
                    .frame(width: side * 0.44, height: side * 0.44)
                    .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: side * 0.008))
                    .shadow(color: .black.opacity(0.35), radius: side * 0.02, y: side * 0.01)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(side * 0.06)
            case .duo:
                fill(photo).grayscale(1).contrast(1.25)
                    .colorMultiply(theme.accent)
                    .overlay { (theme.accent.opacity(0.15) as Color).blendMode(.screen) }
                glyph.frame(width: side * 0.44, height: side * 0.44)
                    .shadow(color: .black.opacity(0.45), radius: side * 0.025)
            }
        }
        .frame(width: side, height: side)
        .clipped()
    }

    private var glyph: some View {
        Color.white.mask(AppGlyph(app: app))
    }

    private func fill(_ img: UIImage) -> some View {
        Image(uiImage: img).resizable().scaledToFill()
            .frame(width: side, height: side).clipped()
    }

    /// The face as a square 512 px picture, ready to save as the app's icon.
    @MainActor static func render(_ look: IconMakerLook, photo: UIImage, cutout: UIImage?, app: CatalogApp, theme: PlugdTheme) -> UIImage? {
        let r = ImageRenderer(content: IconMakerFace(look: look, photo: photo, cutout: cutout, app: app, theme: theme, side: 512))
        r.scale = 1
        return r.uiImage
    }
}

/// Pick a look for a photo you chose, see it as a real icon, then save it.
struct IconMakerSheet: View {
    let photo: UIImage
    let app: CatalogApp
    let theme: PlugdTheme
    let onSave: (UIImage) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var look: IconMakerLook = .logo
    @State private var cutout: UIImage?
    @State private var lifting = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    IconMakerFace(look: look, photo: photo, cutout: cutout, app: app, theme: theme, side: 150)
                        .clipShape(RoundedRectangle(cornerRadius: 150 * 0.225, style: .continuous))
                        .shadow(color: .black.opacity(0.3), radius: 16, y: 8)
                        .padding(.top, 12)
                    Text(app.name).font(.footnote.weight(.medium)).foregroundStyle(.secondary)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 16) {
                        ForEach(IconMakerLook.allCases) { l in
                            Button { Haptics.select(); look = l } label: {
                                VStack(spacing: 6) {
                                    IconMakerFace(look: l, photo: photo, cutout: cutout, app: app, theme: theme, side: 76)
                                        .clipShape(RoundedRectangle(cornerRadius: 76 * 0.225, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 76 * 0.225, style: .continuous)
                                            .stroke(look == l ? theme.accent : .clear, lineWidth: 3).padding(-4))
                                        .overlay { if l == .cutout && lifting { ProgressView() } }
                                    Text(l.title).font(.caption).foregroundStyle(look == l ? .primary : .secondary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal)

                    Text("The logo is the app's real one when Plugd has it.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .padding(.bottom, 30)
            }
            .background(ScreenBackground(theme: theme))
            .navigationTitle("Make an icon")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Use it") {
                        if let img = IconMakerFace.render(look, photo: photo, cutout: cutout, app: app, theme: theme) {
                            onSave(img)
                            Haptics.success()
                        }
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .task {
                cutout = await SubjectLift.lift(photo)
                lifting = false
            }
        }
        .tint(theme.accent)
        .preferredColorScheme(theme.scheme)
    }
}

/// A picked photo, so a sheet can open for it.
struct IdentifiedPhoto: Identifiable {
    let id = UUID()
    let image: UIImage
}

/// One photo for every picked app: each icon gets the photo plus its own real logo.
struct PhotoSetSheet: View {
    let photo: UIImage
    @ObservedObject var store: IconStore
    let theme: PlugdTheme
    @Environment(\.dismiss) private var dismiss
    @State private var look: IconMakerLook = .logo
    @State private var working = false
    @State private var done = 0

    private let looks: [IconMakerLook] = [.logo, .duo, .badge]
    private var apps: [CatalogApp] { store.selectedApps }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    Picker("Look", selection: $look) {
                        ForEach(looks) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal)

                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 4), spacing: 18) {
                        ForEach(apps.prefix(16)) { app in
                            VStack(spacing: 5) {
                                IconMakerFace(look: look, photo: photo, cutout: nil, app: app, theme: theme, side: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 62 * 0.225, style: .continuous))
                                    .shadow(color: .black.opacity(0.25), radius: 6, y: 3)
                                Text(store.label(for: app)).font(.system(size: 11)).lineLimit(1)
                            }
                        }
                    }
                    .padding(.horizontal, 20)

                    if working {
                        ProgressView(value: Double(done), total: Double(max(apps.count, 1)))
                            .padding(.horizontal, 30)
                        Text("Made \(done) of \(apps.count)").font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Makes \(apps.count) icons. You can still change any one later.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 16)
            }
            .background(ScreenBackground(theme: theme))
            .navigationTitle("One photo, all icons")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Cancel") { dismiss() }.disabled(working) }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Make all") { Task { await makeAll() } }
                        .fontWeight(.semibold).disabled(working || apps.isEmpty)
                }
            }
        }
        .tint(theme.accent)
        .preferredColorScheme(theme.scheme)
        .interactiveDismissDisabled(working)
    }

    private func makeAll() async {
        working = true
        done = 0
        let small = PhotoBank.downscale(photo, maxSide: 700)
        for app in apps {
            if let img = IconMakerFace.render(look, photo: small, cutout: nil, app: app, theme: theme) {
                store.setPhoto(img, for: app.id)
            }
            done += 1
            await Task.yield()
        }
        Haptics.success()
        working = false
        dismiss()
    }
}
