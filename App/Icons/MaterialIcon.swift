import SwiftUI
import UIKit

// MARK: - Real app glyphs

/// Real app logos as white masks (Simple Icons, CC0), else the app's SF Symbol.
enum GlyphBank {
    private static let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 400
        return c
    }()

    static func image(_ app: CatalogApp) -> UIImage? {
        let k = app.id as NSString
        if let c = cache.object(forKey: k) { return c }
        // File names are plain ASCII ("Pokémon GO" -> pokemongo).
        let file = app.id.folding(options: .diacriticInsensitive, locale: nil)
        guard let u = Bundle.main.url(forResource: file, withExtension: "png", subdirectory: "Glyphs"),
              let img = UIImage(contentsOfFile: u.path) else { return nil }
        cache.setObject(img, forKey: k)
        return img
    }

    static func hasLogo(_ app: CatalogApp) -> Bool { image(app) != nil }

    /// The glyph shrunk to n x n hard pixels, for block and 8-bit looks.
    static func pixel(_ app: CatalogApp, _ n: Int) -> UIImage? {
        let k = "px\(n)-\(app.id)" as NSString
        if let c = cache.object(forKey: k) { return c }
        let cfg = UIImage.SymbolConfiguration(pointSize: 120, weight: .bold)
        guard let src = image(app) ?? UIImage(systemName: app.symbol, withConfiguration: cfg)?.withTintColor(.white, renderingMode: .alwaysOriginal),
              let cg = src.cgImage ?? UIGraphicsImageRenderer(size: src.size).image(actions: { _ in src.draw(at: .zero) }).cgImage
        else { return nil }
        let w = n, h = n
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                  space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let raw = ctx.data
        else { return nil }
        ctx.interpolationQuality = .high
        let sw = CGFloat(cg.width), sh = CGFloat(cg.height)
        let s = min(CGFloat(w) / sw, CGFloat(h) / sh) * (image(app) == nil ? 0.86 : 1)
        let dw = sw * s, dh = sh * s
        ctx.draw(cg, in: CGRect(x: (CGFloat(w) - dw) / 2, y: (CGFloat(h) - dh) / 2, width: dw, height: dh))
        let stride = ctx.bytesPerRow
        let buf = raw.bindMemory(to: UInt8.self, capacity: stride * h)
        for y in 0..<h { for x in 0..<w {
            let i = y * stride + x * 4
            let on: UInt8 = buf[i + 3] > 100 ? 255 : 0
            buf[i] = on; buf[i + 1] = on; buf[i + 2] = on; buf[i + 3] = on
        } }
        guard let out = ctx.makeImage() else { return nil }
        let img = UIImage(cgImage: out)
        cache.setObject(img, forKey: k)
        return img
    }
}

/// The app's glyph, filling its frame. Used as a mask.
struct AppGlyph: View {
    let app: CatalogApp
    var pixel = 0
    var monogram = false
    var design: Font.Design = .rounded

    var body: some View {
        GeometryReader { g in
            Group {
                if monogram {
                    Text(app.initial)
                        .font(.system(size: g.size.height * 0.86, weight: .black, design: design))
                        .minimumScaleFactor(0.2)
                } else if pixel > 0, let p = GlyphBank.pixel(app, pixel) {
                    Image(uiImage: p).resizable().interpolation(.none)
                } else if let img = GlyphBank.image(app) {
                    Image(uiImage: img).resizable().interpolation(.high)
                } else {
                    Image(systemName: app.symbol).resizable().scaledToFit()
                        .fontWeight(.semibold)
                        .padding(g.size.width * 0.07)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
    }
}

// MARK: - Looks

/// How one theme draws its icons: the plate behind, the material of the glyph, and the edge.
struct IconLook {
    enum Plate {
        case blurPhoto(dim: Double)      // soft slice of a theme subject photo, like velvet or frosted glass
        case photo(dim: Double)          // sharp slice of a theme subject photo
        case velvet(Color)               // deep fabric color with soft light
        case solid(Color)
        case cycle                       // a different theme color per app
        case gradient(Color, Color)
        case glass
        case paper(Color)
        case halftone(Color)
        case blocks([Color])             // 8-bit blocks
        case none                        // glyph floats on the wallpaper
    }
    enum Fill {
        case gold, silver, rose, ice, holo, ember, candy, chalk, comic, emboss
        case lights([Color])             // fairy-light bulbs along the glyph
        case neon                        // glowing tube in the tint
        case solid                       // flat tint
        case brand                       // the app's own color
        case photo                       // glyph cut out of a theme subject photo
        case pixel                       // hard 8-bit pixels in the tint
        case sticker                     // white die-cut sticker with a tint edge
        case duo                         // two-tone gradient in the tint
    }
    enum Edge { case none, thin(Color), gold, silver, glow, double(Color), stitch(Color), thick(Color) }

    var plate: Plate
    var fill: Fill
    var tints: [Color]
    var edge: Edge = .none
    var corner: CGFloat = 0.225
    var scale: CGFloat = 0.58
    var tilt = false

    func tint(_ seed: Int) -> Color { tints.isEmpty ? .white : tints[seed % tints.count] }
}

enum Metal {
    static let gold = LinearGradient(colors: [Color(hex: "6B4A0C"), Color(hex: "F7DC83"), Color(hex: "B8860B"), Color(hex: "FFF3C2"), Color(hex: "8A6512")],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
    static let silver = LinearGradient(colors: [Color(hex: "5A5F66"), Color(hex: "F4F6F8"), Color(hex: "9AA0A6"), Color(hex: "FFFFFF"), Color(hex: "6B7077")],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
    static let rose = LinearGradient(colors: [Color(hex: "7A3B3B"), Color(hex: "F8C8B8"), Color(hex: "C77F6E"), Color(hex: "FFE6DC"), Color(hex: "8E4C45")],
                                     startPoint: .topLeading, endPoint: .bottomTrailing)
    static let ice = LinearGradient(colors: [.white, Color(hex: "C9EEFF"), Color(hex: "7CC8F0"), Color(hex: "E8FAFF")],
                                    startPoint: .top, endPoint: .bottom)
    static let ember = LinearGradient(colors: [Color(hex: "FFF1B0"), Color(hex: "FFB02E"), Color(hex: "FF5A1A")],
                                      startPoint: .top, endPoint: .bottom)
    static let holo = AngularGradient(colors: [Color(hex: "FFB3E6"), Color(hex: "B3C7FF"), Color(hex: "A3FFE0"), Color(hex: "FFF5A3"), Color(hex: "FFB3E6")],
                                      center: .center)
}

enum IconLooks {
    static let fairy = ["FFE7A0", "FF4040", "3DDC74", "FFC23C", "5AA8FF"].map { Color(hex: $0) }

    static func look(for t: PlugdTheme) -> IconLook {
        let c = t.colors
        let c0 = t.c0, c1 = t.c1, c2 = c.count > 2 ? c[2] : t.accent, c3 = c.count > 3 ? c[3] : t.accent
        typealias L = IconLook
        switch t.id {
        case "kilnCourt": return L(plate: .paper(t.c0), fill: .solid, tints: [t.glyph], edge: .thin(t.accent.opacity(0.44)), corner: 0.27)
        case "signalCoast": return L(plate: .gradient(t.c2, t.c1), fill: .solid, tints: [t.glyph], edge: .thin(t.accent.opacity(0.34)), corner: 0.24)
        case "lastTram": return L(plate: .gradient(t.c2, t.c0), fill: .solid, tints: [t.glyph], edge: .thin(t.c3.opacity(0.56)), corner: 0.25)
        case "citrusHour": return L(plate: .gradient(t.c0, t.c1), fill: .solid, tints: [t.glyph], edge: .thin(t.c2.opacity(0.8)), corner: 0.31)
        case "soundings": return L(plate: .paper(c1), fill: .solid, tints: [t.glyph], edge: .thin(t.accent.opacity(0.4)), corner: 0.22)
        case "blackIris": return L(plate: .velvet(t.c1), fill: .solid, tints: [t.glyph], edge: .thin(t.accent.opacity(0.45)), corner: 0.26)
        // Holiday
        case "northPole": return L(plate: .velvet(Color(hex: "6E0B16")), fill: .lights(fairy), tints: [], edge: .gold, corner: 0.24, scale: 0.7)
        case "candyCane": return L(plate: .velvet(Color(hex: "0F3D2A")), fill: .candy, tints: [], edge: .thin(.white.opacity(0.85)), corner: 0.3, scale: 0.64)
        case "silentNight": return L(plate: .blurPhoto(dim: 0.45), fill: .gold, tints: [], edge: .gold, corner: 0.5, scale: 0.52)
        case "twinkle": return L(plate: .none, fill: .lights([Color(hex: "FFE7A0"), Color(hex: "FFD27A"), Color(hex: "FFF6D8")]), tints: [], scale: 0.72)
        case "gingerbread": return L(plate: .gradient(Color(hex: "B8733A"), Color(hex: "7A4420")), fill: .solid, tints: [Color(hex: "FFF8EC")], edge: .stitch(Color(hex: "FFF8EC")), corner: 0.32)
        case "evergreen": return L(plate: .velvet(Color(hex: "0B3D2E")), fill: .gold, tints: [], edge: .gold)
        case "frostbite": return L(plate: .solid(Color(hex: "0E2233").opacity(0.78)), fill: .ice, tints: [], edge: .thin(.white.opacity(0.7)), corner: 0.26)
        case "countdown": return L(plate: .solid(Color(hex: "0A0A0A")), fill: .gold, tints: [], edge: .gold, corner: 0.5, scale: 0.5)
        case "loveLetter": return L(plate: .paper(Color(hex: "FFE4E8")), fill: .rose, tints: [], corner: 0.3)
        case "crush": return L(plate: .solid(Color(hex: "14030B").opacity(0.85)), fill: .neon, tints: [Color(hex: "FF2E88")], edge: .glow, corner: 0.28)
        case "bloom": return L(plate: .photo(dim: 0.1), fill: .solid, tints: [.white], edge: .thin(.white.opacity(0.8)), corner: 0.5, scale: 0.5)
        case "rainyDay": return L(plate: .glass, fill: .silver, tints: [], edge: .thin(.white.opacity(0.35)))
        case "poolDay": return L(plate: .velvet(Color(hex: "F2FBFD")), fill: .solid, tints: [Color(hex: "0796B5")], edge: .thin(Color(hex: "7FD8E8")), corner: 0.32)
        case "tropical": return L(plate: .cycle, fill: .solid, tints: [Color(hex: "062A2A")], corner: 0.5, scale: 0.5)
        case "goldenHour": return L(plate: .solid(Color(hex: "1A0907").opacity(0.75)), fill: .photo, tints: [], edge: .thin(Color(hex: "FFD39A").opacity(0.6)))
        case "harvest": return L(plate: .blurPhoto(dim: 0.35), fill: .emboss, tints: [Color(hex: "FCD9A5")], edge: .stitch(Color(hex: "FCD9A5")), corner: 0.2)
        case "maple": return L(plate: .paper(Color(hex: "FFF3E6")), fill: .solid, tints: [Color(hex: "C2410C"), Color(hex: "7C2D12"), Color(hex: "D97706")], corner: 0.26)
        case "pumpkinNight": return L(plate: .none, fill: .ember, tints: [], scale: 0.66)
        case "haunt": return L(plate: .blurPhoto(dim: 0.55), fill: .neon, tints: [Color(hex: "9EF01A")], edge: .thin(Color(hex: "7B2CBF")))
        // Pop culture and play
        case "heroSplash": return L(plate: .halftone(Color(hex: "FACC15")), fill: .comic, tints: [Color(hex: "1D4ED8")], edge: .thick(.black), corner: 0.18)
        case "villainHour": return L(plate: .velvet(Color(hex: "2E1065")), fill: .neon, tints: [Color(hex: "A3E635")], edge: .thin(Color(hex: "A3E635").opacity(0.5)))
        case "popArt": return L(plate: .halftone(Color(hex: "FF4FA3")), fill: .comic, tints: [Color(hex: "FFD400")], edge: .thick(.black), corner: 0.12, tilt: true)
        case "blockBuilder": return L(plate: .blocks([Color(hex: "6BBF3A"), Color(hex: "5AA531"), Color(hex: "8B5A2B"), Color(hex: "75491F")]), fill: .pixel, tints: [.white], corner: 0.06, scale: 0.6)
        case "blockNight": return L(plate: .blocks([Color(hex: "3A3A44"), Color(hex: "2B2B33"), Color(hex: "4B3621"), Color(hex: "3C2B1A")]), fill: .pixel, tints: [Color(hex: "57F287"), Color(hex: "3FD0FF"), Color(hex: "FFD447")], corner: 0.06, scale: 0.6)
        case "toyBox": return L(plate: .cycle, fill: .solid, tints: [.white], edge: .thick(.white.opacity(0.9)), corner: 0.34, scale: 0.52)
        case "pixelQuest": return L(plate: .solid(Color(hex: "1D1247")), fill: .pixel, tints: [Color(hex: "FFD166"), Color(hex: "E85D75"), Color(hex: "7BE0AD")], edge: .thick(Color(hex: "FFD166")), corner: 0.08)
        case "arcade": return L(plate: .solid(Color(hex: "05010F").opacity(0.9)), fill: .neon, tints: [Color(hex: "00F0FF"), Color(hex: "FF00E5"), Color(hex: "FFE600")], edge: .glow, corner: 0.2)
        case "handheldGreen": return L(plate: .solid(Color(hex: "9BBC0F")), fill: .pixel, tints: [Color(hex: "0F380F")], edge: .thick(Color(hex: "306230")), corner: 0.1)
        case "brainrot": return L(plate: .cycle, fill: .sticker, tints: [Color(hex: "F72585"), Color(hex: "7B2FF7"), Color(hex: "FFEA00")], corner: 0.3, scale: 0.6, tilt: true)
        case "auraFarm": return L(plate: .solid(.black), fill: .silver, tints: [], edge: .silver, corner: 0.26)
        case "stickerBomb": return L(plate: .none, fill: .sticker, tints: [Color(hex: "4CC9F0"), Color(hex: "7209B7"), Color(hex: "FF5D8F"), Color(hex: "FFB703")], scale: 0.78, tilt: true)
        case "sketchbook": return L(plate: .paper(Color(hex: "FBF8EF")), fill: .solid, tints: [Color(hex: "1E3A5F")], edge: .thin(Color(hex: "1E3A5F").opacity(0.6)), corner: 0.22, tilt: true)
        case "chalkboard": return L(plate: .solid(Color(hex: "2B3830")), fill: .chalk, tints: [], edge: .stitch(.white.opacity(0.5)), corner: 0.16)
        // Coder palettes
        case "dracula": return L(plate: .solid(Color(hex: "282A36")), fill: .duo, tints: [Color(hex: "BD93F9"), Color(hex: "FF79C6"), Color(hex: "8BE9FD"), Color(hex: "50FA7B")], corner: 0.26)
        case "nord": return L(plate: .gradient(Color(hex: "434C5E"), Color(hex: "2E3440")), fill: .solid, tints: [Color(hex: "88C0D0"), Color(hex: "ECEFF4")], edge: .thin(Color(hex: "88C0D0").opacity(0.4)))
        case "catppuccin": return L(plate: .cycle, fill: .solid, tints: [Color(hex: "1E1E2E")], corner: 0.34, scale: 0.52)
        case "catppuccinLatte": return L(plate: .paper(Color(hex: "EFF1F5")), fill: .duo, tints: [Color(hex: "EA76CB"), Color(hex: "8839EF"), Color(hex: "1E66F5"), Color(hex: "40A02B")], corner: 0.3)
        case "gruvbox": return L(plate: .solid(Color(hex: "3C3836")), fill: .solid, tints: [Color(hex: "FABD2F"), Color(hex: "FE8019"), Color(hex: "B8BB26"), Color(hex: "83A598")], edge: .thick(Color(hex: "282828")), corner: 0.14)
        case "tokyoNight": return L(plate: .solid(Color(hex: "1A1B26").opacity(0.9)), fill: .neon, tints: [Color(hex: "7AA2F7"), Color(hex: "BB9AF7")], edge: .thin(Color(hex: "7AA2F7").opacity(0.4)))
        case "rosePine": return L(plate: .solid(Color(hex: "26233A")), fill: .rose, tints: [], corner: 0.3)
        case "rosePineDawn": return L(plate: .paper(Color(hex: "FAF4ED")), fill: .solid, tints: [Color(hex: "D7827E"), Color(hex: "286983"), Color(hex: "907AA9")], corner: 0.3)
        case "solarized": return L(plate: .solid(Color(hex: "073642")), fill: .solid, tints: [Color(hex: "268BD2"), Color(hex: "B58900"), Color(hex: "2AA198"), Color(hex: "D33682")], corner: 0.2)
        case "everforest": return L(plate: .blurPhoto(dim: 0.4), fill: .solid, tints: [Color(hex: "DBBC7F"), Color(hex: "A7C080")], edge: .thin(Color(hex: "A7C080").opacity(0.4)))
        case "kanagawa": return L(plate: .blurPhoto(dim: 0.5), fill: .solid, tints: [Color(hex: "DCD7BA")], edge: .double(Color(hex: "DCD7BA").opacity(0.5)), corner: 0.12)
        case "synthwave84": return L(plate: .gradient(Color(hex: "2A2139"), Color(hex: "120B1E")), fill: .neon, tints: [Color(hex: "FF7EDB"), Color(hex: "36F9F6"), Color(hex: "FEDE5D")], edge: .glow, corner: 0.2)
        case "oneDark": return L(plate: .solid(Color(hex: "282C34")), fill: .solid, tints: [Color(hex: "61AFEF"), Color(hex: "C678DD"), Color(hex: "98C379"), Color(hex: "E5C07B")], corner: 0.24)
        case "nightOwl": return L(plate: .glass, fill: .neon, tints: [Color(hex: "82AAFF"), Color(hex: "C792EA"), Color(hex: "7FDBCA")], corner: 0.3)
        // Places
        case "tokyoNeon": return L(plate: .solid(Color(hex: "05040A").opacity(0.7)), fill: .neon, tints: [Color(hex: "FF2A6D"), Color(hex: "05D9E8"), Color(hex: "D1F7FF")], edge: .glow, corner: 0.24)
        case "campfire": return L(plate: .blurPhoto(dim: 0.5), fill: .ember, tints: [], edge: .stitch(Color(hex: "FFBA08").opacity(0.5)), corner: 0.26)
        case "deepSpace": return L(plate: .blurPhoto(dim: 0.35), fill: .holo, tints: [], edge: .thin(Color(hex: "C9C3FF").opacity(0.4)), corner: 0.5, scale: 0.5)
        case "lavaLamp": return L(plate: .gradient(Color(hex: "FF4D6D"), Color(hex: "3D0A2A")), fill: .solid, tints: [Color(hex: "FFE0B0")], corner: 0.5, scale: 0.5)
        case "espresso": return L(plate: .velvet(Color(hex: "3C2A21")), fill: .gold, tints: [], edge: .thin(Color(hex: "D4A373").opacity(0.6)), corner: 0.3)
        case "skiLodge": return L(plate: .blurPhoto(dim: 0.3), fill: .solid, tints: [Color(hex: "F2E8DA")], edge: .stitch(Color(hex: "F2E8DA").opacity(0.7)), corner: 0.28)
        case "citySnow": return L(plate: .glass, fill: .solid, tints: [.white], edge: .thin(.white.opacity(0.5)), corner: 0.5, scale: 0.48)
        case "hotCocoa": return L(plate: .velvet(Color(hex: "4A2C1E")), fill: .emboss, tints: [Color(hex: "F6EBDD")], edge: .thin(Color(hex: "B8865B")), corner: 0.34)
        case "sakuraNight": return L(plate: .blurPhoto(dim: 0.4), fill: .rose, tints: [], edge: .thin(Color(hex: "FFE3EE").opacity(0.5)), corner: 0.5, scale: 0.5)
        case "desertNight": return L(plate: .none, fill: .gold, tints: [], scale: 0.66)
        case "volcano": return L(plate: .photo(dim: 0.55), fill: .ember, tints: [], edge: .thin(Color(hex: "FF4D1A").opacity(0.5)), corner: 0.18)
        case "thunder": return L(plate: .none, fill: .neon, tints: [Color(hex: "B8C4FF")], scale: 0.68)
        case "jellyfish": return L(plate: .none, fill: .neon, tints: [Color(hex: "39D5FF"), Color(hex: "FF7AE0")], scale: 0.68)
        case "lightTrails": return L(plate: .blurPhoto(dim: 0.5), fill: .neon, tints: [Color(hex: "FF3D6E"), Color(hex: "FFC24A")], edge: .thin(.white.opacity(0.2)))
        case "koiPond": return L(plate: .photo(dim: 0.15), fill: .solid, tints: [Color(hex: "FFF6E8")], edge: .thin(Color(hex: "FF8A3D").opacity(0.8)), corner: 0.5, scale: 0.5)
        case "alpine": return L(plate: .gradient(Color(hex: "7FA6C9"), Color(hex: "2F4A68")), fill: .solid, tints: [.white], corner: 0.24)
        case "rainforest": return L(plate: .photo(dim: 0.25), fill: .solid, tints: [Color(hex: "E8FFF0")], edge: .thin(.white.opacity(0.5)), corner: 0.3)
        case "milkyWay": return L(plate: .none, fill: .holo, tints: [], scale: 0.66)
        case "carbon": return L(plate: .photo(dim: 0.2), fill: .silver, tints: [], edge: .silver, corner: 0.2)
        // Core
        case "neonVolt": return L(plate: .solid(Color(hex: "070B16").opacity(0.9)), fill: .neon, tints: [Color(hex: "7CFF4F"), Color(hex: "00D4FF")], edge: .glow, corner: 0.26)
        case "midnightGlass": return L(plate: .glass, fill: .solid, tints: [Color(hex: "E6ECFF")], edge: .thin(.white.opacity(0.45)))
        case "sunsetDrive": return L(plate: .gradient(Color(hex: "FF7A59"), Color(hex: "7B2CBF")), fill: .solid, tints: [.white], corner: 0.26)
        case "matcha": return L(plate: .paper(Color(hex: "F1F5E6")), fill: .solid, tints: [Color(hex: "4E6B3A")], corner: 0.3)
        case "cherryBlossom": return L(plate: .photo(dim: 0.05), fill: .solid, tints: [.white], edge: .thin(.white.opacity(0.9)), corner: 0.5, scale: 0.5)
        case "oceanDeep": return L(plate: .blurPhoto(dim: 0.35), fill: .ice, tints: [], edge: .thin(Color(hex: "7FE3FF").opacity(0.4)))
        case "monoNoir": return L(plate: .solid(.black), fill: .solid, tints: [.white], edge: .thin(.white.opacity(0.5)), corner: 0.2)
        case "paperWhite": return L(plate: .solid(.white), fill: .brand, tints: [], corner: 0.24, scale: 0.56)
        case "vaporwave": return L(plate: .gradient(Color(hex: "FF71CE"), Color(hex: "01CDFE")), fill: .silver, tints: [], edge: .thin(.white.opacity(0.6)), corner: 0.12)
        case "ember": return L(plate: .solid(Color(hex: "120604").opacity(0.85)), fill: .ember, tints: [], edge: .thin(Color(hex: "FF7A1A").opacity(0.5)))
        case "borealis": return L(plate: .none, fill: .neon, tints: [Color(hex: "6CFFB8"), Color(hex: "7DD3FC")], scale: 0.66)
        case "lavenderHaze": return L(plate: .gradient(Color(hex: "C8B6FF"), Color(hex: "8E7CC3")), fill: .solid, tints: [.white], corner: 0.34)
        case "goldRush": return L(plate: .photo(dim: 0.55), fill: .gold, tints: [], edge: .gold, corner: 0.22)
        case "forest": return L(plate: .photo(dim: 0.35), fill: .solid, tints: [Color(hex: "F2EEDC")], corner: 0.26)
        case "candyPop": return L(plate: .cycle, fill: .solid, tints: [Color(hex: "7A2E5E")], edge: .thin(.white.opacity(0.9)), corner: 0.5, scale: 0.56)
        case "cyberRed": return L(plate: .solid(Color(hex: "0A0000").opacity(0.9)), fill: .neon, tints: [Color(hex: "FF1F3D")], edge: .glow, corner: 0.08)
        case "arctic": return L(plate: .gradient(Color(hex: "F3FBFF"), Color(hex: "CFE6F5")), fill: .solid, tints: [Color(hex: "2E7FB8")], edge: .thin(Color(hex: "8EC5E8")), corner: 0.3)
        default: break
        }
        // Custom themes: build a look from the chosen style.
        switch t.iconStyle {
        case .neon: return L(plate: .solid(c0.opacity(0.9)), fill: .neon, tints: [t.accent], edge: .glow)
        case .glass: return L(plate: .glass, fill: .solid, tints: [t.glyph], edge: .thin(.white.opacity(0.45)))
        case .mono: return L(plate: .solid(c1), fill: .solid, tints: [t.glyph])
        case .comic: return L(plate: .halftone(t.accent), fill: .comic, tints: [c2], edge: .thick(.black), corner: 0.18)
        case .pixel, .blocky: return L(plate: .solid(c1), fill: .pixel, tints: [t.accent, c3], corner: 0.08)
        case .sticker: return L(plate: .none, fill: .sticker, tints: [t.accent, c2], scale: 0.76, tilt: true)
        case .photo, .real3D: return L(plate: .blurPhoto(dim: 0.35), fill: .solid, tints: [.white], edge: .thin(.white.opacity(0.4)))
        default: return L(plate: .gradient(c2, c1), fill: .solid, tints: [t.glyph], corner: 0.24)
        }
    }
}

// MARK: - The icon

struct MaterialIcon: View {
    let app: CatalogApp
    let theme: PlugdTheme
    var size: CGFloat
    var rounded = true
    var monogram = false

    private var seed: Int { app.id.unicodeScalars.reduce(7) { ($0 &* 31 &+ Int($1.value)) & 0x3fffffff } }

    var body: some View {
        let look = IconLooks.look(for: theme)
        let r = size * look.corner
        ZStack {
            plate(look)
            glyph(look)
                .frame(width: size * look.scale, height: size * look.scale)
                .rotationEffect(.degrees(look.tilt ? Double(seed % 17) - 8 : 0))
            edge(look, r: r)
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: rounded ? r : 0, style: .continuous))
    }

    // Plate

    @ViewBuilder private func plate(_ look: IconLook) -> some View {
        switch look.plate {
        case .none:
            if !rounded { theme.c0 }   // exported icons need a background
        case .blurPhoto(let dim): photoSlice(blur: size * 0.09, dim: dim)
        case .photo(let dim): photoSlice(blur: 0, dim: dim)
        case .velvet(let c):
            ZStack {
                RadialGradient(colors: [c.mix(with: .white, by: 0.18), c, c.mix(with: .black, by: 0.55)], center: .init(x: 0.35, y: 0.25), startRadius: 0, endRadius: size * 0.9)
                Grain(color: .black, alpha: 0.18, seed: seed, step: size / 26)
            }
        case .solid(let c): c
        case .cycle:
            let p = theme.colors.filter { $0.luminance > 0.18 }
            (p.isEmpty ? theme.accent : p[seed % p.count])
                .overlay(LinearGradient(colors: [.white.opacity(0.25), .clear], startPoint: .top, endPoint: .center))
        case .gradient(let a, let b): LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .glass:
            ZStack {
                theme.c1.opacity(0.35)
                LinearGradient(colors: [.white.opacity(0.28), .white.opacity(0.06)], startPoint: .top, endPoint: .bottom)
            }
        case .paper(let c):
            ZStack { c; Grain(color: .black, alpha: 0.05, seed: seed, step: size / 30) }
        case .halftone(let c):
            ZStack {
                c
                Canvas { ctx, sz in
                    let step = sz.width / 8
                    for r in 0..<9 { for col in 0..<9 {
                        let rad = step * 0.36 * CGFloat(r + col) / 16
                        let x = CGFloat(col) * step + (r % 2 == 0 ? 0 : step / 2), y = CGFloat(r) * step
                        ctx.fill(Path(ellipseIn: CGRect(x: x - rad, y: y - rad, width: rad * 2, height: rad * 2)), with: .color(.black.opacity(0.2)))
                    } }
                }
            }
        case .blocks(let cols):
            Canvas { ctx, sz in
                let n = 8, p = sz.width / CGFloat(n)
                var s = UInt32(truncatingIfNeeded: seed) | 1
                for y in 0..<n { for x in 0..<n {
                    s ^= s << 13; s ^= s >> 17; s ^= s << 5
                    // Top rows take the first two colors (grass), the rest the last two (dirt).
                    let top = y < 2 || (y == 2 && s % 3 == 0)
                    let c = cols[(top ? 0 : 2) + Int(s % 2) % max(1, cols.count - (top ? 0 : 2))]
                    ctx.fill(Path(CGRect(x: CGFloat(x) * p, y: CGFloat(y) * p, width: p + 0.5, height: p + 0.5)), with: .color(c))
                } }
            }
        }
    }

    private func photoSlice(blur: CGFloat, dim: Double) -> some View {
        ZStack {
            // The theme's own subject photos, never a crop of the wallpaper (owner rule).
            if let img = theme.widgetPhoto(seed % 3) {
                let k = seed
                Image(uiImage: img).resizable().scaledToFill()
                    .frame(width: size * 2.6, height: size * 2.6)
                    .offset(x: CGFloat(k % 5 - 2) * size * 0.32, y: CGFloat(k / 5 % 5 - 2) * size * 0.32)
                    .frame(width: size, height: size)
                    .clipped()
                    .blur(radius: blur)
            } else {
                LinearGradient(colors: [theme.c2, theme.c0], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            Color.black.opacity(dim)
            LinearGradient(colors: [.white.opacity(0.16), .clear], startPoint: .top, endPoint: .center)
        }
    }

    // Glyph

    @ViewBuilder private func glyph(_ look: IconLook) -> some View {
        let mask = AppGlyph(app: app, pixel: look.fill.isPixel ? 14 : 0, monogram: monogram, design: theme.fontDesign)
        let tint = look.tint(seed)
        let s = size
        switch look.fill {
        case .gold:
            Metal.gold.mask(mask).shadow(color: .black.opacity(0.6), radius: s * 0.025, y: s * 0.02)
        case .silver:
            Metal.silver.mask(mask).shadow(color: .black.opacity(0.6), radius: s * 0.025, y: s * 0.02)
        case .rose:
            Metal.rose.mask(mask).shadow(color: .black.opacity(0.45), radius: s * 0.025, y: s * 0.015)
        case .ice:
            ZStack {
                Metal.ice
                Grain(color: .white, alpha: 0.55, seed: seed, step: s / 40)
            }
            .mask(mask)
            .shadow(color: Color(hex: "BDEFFF").opacity(0.9), radius: s * 0.05)
            .shadow(color: .black.opacity(0.35), radius: s * 0.02, y: s * 0.015)
        case .holo:
            Metal.holo.mask(mask)
                .shadow(color: .white.opacity(0.7), radius: s * 0.04)
                .shadow(color: Color(hex: "B3C7FF").opacity(0.8), radius: s * 0.1)
        case .ember:
            Metal.ember.mask(mask)
                .shadow(color: Color(hex: "FF7A1A"), radius: s * 0.05)
                .shadow(color: Color(hex: "FF3D00").opacity(0.7), radius: s * 0.12)
        case .candy:
            Canvas { ctx, sz in
                let w = sz.width / 3.2
                for i in -6..<12 {
                    var p = Path()
                    let x = CGFloat(i) * w
                    p.move(to: .init(x: x, y: 0)); p.addLine(to: .init(x: x + w * 0.5, y: 0))
                    p.addLine(to: .init(x: x + w * 0.5 + sz.height, y: sz.height)); p.addLine(to: .init(x: x + sz.height, y: sz.height))
                    ctx.fill(p, with: .color(Color(hex: "E5383B")))
                }
            }
            .background(Color.white)
            .mask(mask)
            .shadow(color: .black.opacity(0.3), radius: s * 0.02, y: s * 0.015)
        case .chalk:
            ZStack {
                Color.white.opacity(0.92)
                Grain(color: Color(hex: "2B3830"), alpha: 0.55, seed: seed, step: s / 34)
            }
            .mask(mask)
        case .comic:
            ZStack {
                Color.black.mask(mask).offset(x: s * 0.04, y: s * 0.045)
                tint.mask(mask)
                    .shadow(color: .black, radius: 0, x: s * 0.012, y: 0).shadow(color: .black, radius: 0, x: -s * 0.012, y: 0)
                    .shadow(color: .black, radius: 0, x: 0, y: s * 0.012).shadow(color: .black, radius: 0, x: 0, y: -s * 0.012)
            }
        case .emboss:
            tint.opacity(0.9).mask(mask)
                .shadow(color: .white.opacity(0.35), radius: 0, x: -s * 0.008, y: -s * 0.008)
                .shadow(color: .black.opacity(0.7), radius: s * 0.01, x: s * 0.012, y: s * 0.014)
        case .lights(let cols):
            ZStack {
                Color(hex: "FFF4D6").mask(mask)
                LightBulbs(colors: cols, seed: seed).mask(mask)
            }
            .shadow(color: Color(hex: "FFD27A").opacity(0.75), radius: s * 0.04)
        case .neon:
            ZStack {
                tint.mask(mask).blur(radius: s * 0.07)
                tint.mask(mask).blur(radius: s * 0.02)
                tint.mix(with: .white, by: 0.55).mask(mask)
            }
        case .solid:
            tint.mask(mask).shadow(color: .black.opacity(tint.luminance > 0.6 ? 0.35 : 0.1), radius: s * 0.025, y: s * 0.012)
        case .brand:
            let b = Color(hex: app.brandHex)
            (b.luminance > 0.82 ? Color.black : b).mask(mask)
        case .photo:
            ZStack {
                if let img = theme.widgetPhoto(seed % 3) {
                    Image(uiImage: img).resizable().scaledToFill()
                        .frame(width: s * look.scale * 1.6, height: s * look.scale * 1.6)
                        .offset(x: CGFloat(seed % 7 - 3) * s * 0.06)
                        .frame(width: s * look.scale, height: s * look.scale).clipped()
                        .saturation(1.3).brightness(0.08)
                } else { theme.accent }
            }
            .mask(mask)
            .shadow(color: .white.opacity(0.8), radius: 0, x: s * 0.008, y: 0).shadow(color: .white.opacity(0.8), radius: 0, x: -s * 0.008, y: 0)
            .shadow(color: .white.opacity(0.8), radius: 0, x: 0, y: s * 0.008).shadow(color: .white.opacity(0.8), radius: 0, x: 0, y: -s * 0.008)
        case .pixel:
            ZStack {
                LinearGradient(colors: [tint.mix(with: .white, by: 0.25), tint], startPoint: .top, endPoint: .bottom).mask(mask)
            }
            .shadow(color: .black.opacity(0.45), radius: 0, x: s * 0.035, y: s * 0.035)
        case .sticker:
            Color.white.mask(mask)
                .shadow(color: tint, radius: 0, x: s * 0.03, y: 0).shadow(color: tint, radius: 0, x: -s * 0.03, y: 0)
                .shadow(color: tint, radius: 0, x: 0, y: s * 0.03).shadow(color: tint, radius: 0, x: 0, y: -s * 0.03)
                .shadow(color: .white, radius: 0, x: s * 0.05, y: 0).shadow(color: .white, radius: 0, x: -s * 0.05, y: 0)
                .shadow(color: .white, radius: 0, x: 0, y: s * 0.05).shadow(color: .white, radius: 0, x: 0, y: -s * 0.05)
                .shadow(color: .black.opacity(0.4), radius: s * 0.03, y: s * 0.03)
        case .duo:
            let t2 = look.tint(seed + 1)
            LinearGradient(colors: [tint, t2], startPoint: .topLeading, endPoint: .bottomTrailing).mask(mask)
        }
    }

    // Edge

    @ViewBuilder private func edge(_ look: IconLook, r: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
        let lw = max(1, size * 0.02)
        switch look.edge {
        case .none: EmptyView()
        case .thin(let c): shape.strokeBorder(c, lineWidth: lw)
        case .thick(let c): shape.strokeBorder(c, lineWidth: max(2, size * 0.055))
        case .gold: shape.strokeBorder(Metal.gold, lineWidth: max(1.5, size * 0.035))
        case .silver: shape.strokeBorder(Metal.silver, lineWidth: max(1.5, size * 0.03))
        case .glow:
            shape.strokeBorder(look.tint(seed), lineWidth: lw).padding(size * 0.05)
                .shadow(color: look.tint(seed), radius: size * 0.05)
        case .double(let c):
            ZStack {
                shape.strokeBorder(c, lineWidth: lw)
                RoundedRectangle(cornerRadius: max(0, r - size * 0.06), style: .continuous).strokeBorder(c, lineWidth: max(0.5, lw * 0.6)).padding(size * 0.06)
            }
        case .stitch(let c):
            RoundedRectangle(cornerRadius: max(0, r - size * 0.07), style: .continuous)
                .strokeBorder(c, style: StrokeStyle(lineWidth: max(1, size * 0.018), dash: [size * 0.05, size * 0.035]))
                .padding(size * 0.07)
        }
    }
}

private extension IconLook.Fill {
    var isPixel: Bool { if case .pixel = self { return true }; return false }
}

/// Fine speckle texture.
struct Grain: View {
    var color: Color
    var alpha: Double
    var seed: Int
    var step: CGFloat
    var body: some View {
        Canvas { ctx, sz in
            var s = UInt32(truncatingIfNeeded: seed &* 2654435761) | 1
            let n = Int((sz.width / max(step, 0.5)) * (sz.height / max(step, 0.5)))
            for _ in 0..<min(n, 1600) {
                s ^= s << 13; s ^= s >> 17; s ^= s << 5
                let x = CGFloat(s % 1000) / 1000 * sz.width
                s ^= s << 13; s ^= s >> 17; s ^= s << 5
                let y = CGFloat(s % 1000) / 1000 * sz.height
                let r = step * (0.25 + CGFloat(s % 7) / 14)
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(color.opacity(alpha * Double(s % 5 + 1) / 5)))
            }
        }
    }
}

/// Glowing fairy-light bulbs on a grid. Masked by a glyph, they trace its shape.
struct LightBulbs: View {
    var colors: [Color]
    var seed: Int
    var body: some View {
        Canvas { ctx, sz in
            let step = sz.width / 13
            var s = UInt32(truncatingIfNeeded: seed) | 1
            for r in 0..<14 { for c in 0..<14 {
                s ^= s << 13; s ^= s >> 17; s ^= s << 5
                if s % 3 != 0 { continue }
                let col = colors[Int(s / 3) % colors.count]
                let x = CGFloat(c) * step + (r % 2 == 0 ? 0 : step / 2), y = CGFloat(r) * step
                let rad = step * 0.3
                ctx.fill(Path(ellipseIn: CGRect(x: x - rad * 1.5, y: y - rad * 1.5, width: rad * 3, height: rad * 3)), with: .color(col.opacity(0.35)))
                ctx.fill(Path(ellipseIn: CGRect(x: x - rad, y: y - rad, width: rad * 2, height: rad * 2)), with: .color(col))
                ctx.fill(Path(ellipseIn: CGRect(x: x - rad * 0.4, y: y - rad * 0.55, width: rad * 0.8, height: rad * 0.7)), with: .color(.white.opacity(0.85)))
            } }
        }
    }
}
