import SwiftUI

/// Searches free, openly licensed photos (Openverse: Flickr, Wikimedia and more) right on the phone.
struct OnlinePhoto: Identifiable, Decodable, Hashable {
    let id: String
    let url: String
    let thumbnail: String?
    let creator: String?
    let license: String?
}

private struct OpenverseResponse: Decodable { let results: [OnlinePhoto] }

@MainActor
final class OnlinePhotoSearch: ObservableObject {
    @Published var results: [OnlinePhoto] = []
    @Published var loading = false
    @Published var failed = false
    private var task: Task<Void, Never>?

    func search(_ q: String) {
        task?.cancel()
        let term = q.trimmingCharacters(in: .whitespaces)
        guard !term.isEmpty else { return }
        loading = true; failed = false
        task = Task {
            let r = await Self.find(term)
            if !Task.isCancelled { results = r ?? []; failed = r == nil; loading = false }
        }
    }

    /// Free, openly licensed photos for a word (tall, large, safe). nil when the library can't be reached.
    static func find(_ term: String, count: Int = 30) async -> [OnlinePhoto]? {
        var c = URLComponents(string: "https://api.openverse.org/v1/images/")!
        c.queryItems = [.init(name: "q", value: term), .init(name: "aspect_ratio", value: "tall"),
                        .init(name: "size", value: "large"), .init(name: "page_size", value: "\(count)"),
                        .init(name: "mature", value: "false")]
        var req = URLRequest(url: c.url!, timeoutInterval: 20)
        req.setValue("Plugd/0.5 (personal iPhone app)", forHTTPHeaderField: "User-Agent")
        guard let (data, _) = try? await URLSession.shared.data(for: req),
              let r = try? JSONDecoder().decode(OpenverseResponse.self, from: data) else { return nil }
        return r.results
    }

    static func image(_ p: OnlinePhoto) async -> UIImage? {
        for s in [p.url, p.thumbnail].compactMap({ $0 }) {
            guard let u = URL(string: s) else { continue }
            var req = URLRequest(url: u, timeoutInterval: 30)
            req.setValue("Plugd/0.5 (personal iPhone app)", forHTTPHeaderField: "User-Agent")
            // Decode straight to phone size: library originals can be huge.
            if let (d, _) = try? await URLSession.shared.data(for: req), let img = PhotoBank.thumbnail(d, maxSide: 1600) {
                return img
            }
        }
        return nil
    }
}

struct OnlinePhotosView: View {
    var max = 6
    let onPick: ([UIImage]) -> Void
    @Environment(\.dismiss) private var dismiss
    @StateObject private var search = OnlinePhotoSearch()
    @State private var query = ""
    @State private var picked: [OnlinePhoto] = []
    @State private var fetching = false

    private let ideas = ["Christmas lights", "Neon city", "Galaxy", "Mountains", "Ocean", "Sports car", "Cats", "Sunset",
                         "Snow", "Cherry blossom", "Aurora", "Rain", "Skyline", "Forest", "Flowers", "Fireworks"]
    private let cols = [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(ideas, id: \.self) { i in
                                Button(i) { query = i; search.search(i) }
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(Capsule().fill(Color.primary.opacity(query == i ? 0.18 : 0.07)))
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
                    if search.loading {
                        ProgressView().frame(maxWidth: .infinity).padding(40)
                    } else if search.failed {
                        Text("Couldn't reach the photo library. Check your connection and try again.")
                            .font(.subheadline).foregroundStyle(.secondary).padding(.top, 30)
                    } else if search.results.isEmpty {
                        Text("Search free photos, or tap an idea above.").font(.subheadline).foregroundStyle(.secondary).padding(.top, 30)
                    }
                    LazyVGrid(columns: cols, spacing: 6) {
                        ForEach(search.results) { p in
                            let n = picked.firstIndex(of: p)
                            Button {
                                if let n { picked.remove(at: n) } else if picked.count < max { picked.append(p) }
                                Haptics.select()
                            } label: {
                                AsyncImage(url: URL(string: p.thumbnail ?? p.url)) { img in
                                    img.resizable().scaledToFill()
                                } placeholder: { Color.primary.opacity(0.08) }
                                .frame(height: 190).frame(maxWidth: .infinity).clipped()
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(alignment: .topTrailing) {
                                    if let n {
                                        Text("\(n + 1)").font(.caption.weight(.heavy)).foregroundStyle(.white)
                                            .frame(width: 24, height: 24).background(Circle().fill(Color.accentColor)).padding(6)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if !search.results.isEmpty {
                        Text("Free photos from Openverse. Each keeps its creator's license.").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(16)
            }
            .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search free photos")
            .onSubmit(of: .search) { search.search(query) }
            .navigationTitle("Photos online")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button(picked.isEmpty ? "Use" : "Use \(picked.count)") {
                        fetching = true
                        Task {
                            var imgs: [UIImage] = []
                            for p in picked { if let i = await OnlinePhotoSearch.image(p) { imgs.append(i) } }
                            fetching = false
                            onPick(imgs)
                            dismiss()
                        }
                    }
                    .fontWeight(.bold).disabled(picked.isEmpty || fetching)
                }
            }
            .overlay { if fetching { ProgressView().controlSize(.large).padding(30).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20)) } }
        }
        .onAppear { if search.results.isEmpty { query = ideas[0]; search.search(ideas[0]) } }
    }
}
