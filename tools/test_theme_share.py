#!/usr/bin/env python3
"""Exercise the actual PlugdTheme/share codec using Foundation (no simulator required).
Run from the repo root: python3 tools/test_theme_share.py
"""
import os
from pathlib import Path
import re
import subprocess
import tempfile

root = Path(__file__).resolve().parents[1]
source = (root / "Shared/Theme.swift").read_text()
styles = source.split("// MARK: - Style choices", 1)[1].split("// MARK: - Theme", 1)[0]
styles = re.sub(r"    var design: Font\.Design \{.*?\n    }\n", "", styles, flags=re.S)
model = source.split("struct PlugdTheme:", 1)[1].split("    var hasPhotos:", 1)[0]
share = source.split("// MARK: - Share codes", 1)[1]
fixture = r"""
enum ThemeLibrary {
    static let all = [
        PlugdTheme(id: "neonVolt", name: "Neon Volt", vibe: "Neon", palette: ["181922", "22242C", "9575CD", "172A69"],
                   accentHex: "9575CD", glyphHex: "FFFFFF", iconStyle: .photo,
                   wallStyle: .mesh, chargeStyle: .liquid, font: .rounded, isDark: true,
                   photos: ["b:neonVolt", "b:neonVolt_w1"]),
        PlugdTheme(id: "midnightGlass", name: "Midnight Glass", vibe: "Glass", palette: ["151522", "22242C", "9575CD", "172A69"],
                   accentHex: "9575CD", glyphHex: "FFFFFF", iconStyle: .photo,
                   wallStyle: .mesh, chargeStyle: .liquid, font: .rounded, isDark: true)
    ]
    static func theme(id: String) -> PlugdTheme { all.first { $0.id == id } ?? all[0] }
}
enum PhotoBank {
    static func url(_ name: String) -> URL? {
        let path = "Resources/Photos/" + String(name.dropFirst(2)) + ".jpg"
        return FileManager.default.fileExists(atPath: path) ? URL(fileURLWithPath: path) : nil
    }
}

func rawLegacyLink(_ theme: PlugdTheme) throws -> URL {
    let code = try JSONEncoder().encode(theme).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    return URL(string: "plugd://theme?d=\(code)")!
}

let source = ThemeLibrary.all[0]
var orb = source
orb.id = "mix-37ed7e04-126e-4018-8aea-66e2c954895f"
orb.name = "Coast Orb"
orb.isCustom = true
orb.iconsFrom = "neonVolt"
orb.objectsFrom = "midnightGlass"
orb.chargeStyle = .orb
var rings = orb
rings.id = "mix-efc73ef7-f563-4793-bedc-cb408eac428a"
rings.name = "Coast Rings"
rings.chargeStyle = .rings

// Two separate imports into an empty recipient store and a plain persistence round-trip.
let imported = try [orb, rings].map { try PlugdTheme.fromShareURL($0.shareURL!) }
var recipient = [String: PlugdTheme]()
for theme in imported { recipient[theme.id] = theme }
let reopened = try JSONDecoder().decode([String: PlugdTheme].self, from: JSONEncoder().encode(recipient))
precondition(reopened.count == 2 && reopened[orb.id] == nil && reopened[rings.id] == nil)
for (original, copy) in zip([orb, rings], imported) {
    let saved = reopened[copy.id]!
    precondition(saved.name == original.name && saved.chargeStyle == original.chargeStyle)
    precondition(saved.photos == original.photos && saved.appearanceID == original.id)
    precondition(saved.iconSource.id == original.iconSource.id && saved.objectSource.id == original.objectSource.id)
    let copiedAgain = try PlugdTheme.fromShareURL(saved.shareURL!)
    precondition(copiedAgain.appearanceID == original.id && copiedAgain.id != saved.id)
}
let stock = try PlugdTheme.fromShareURL(source.shareURL!)
precondition(stock.appearanceID == source.id && stock.id != source.id)
precondition(stock.iconSource.id == source.id && stock.objectSource.id == source.id)
precondition(stock.photos == source.photos && stock.iconStyle == source.iconStyle)

var photoTheme = source
photoTheme.id = "photo-legacy"
photoTheme.photos = ["photo-legacy.jpg"]
precondition(photoTheme.shareURL == nil)
do {
    _ = try PlugdTheme.fromShareURL(rawLegacyLink(photoTheme))
    fatalError("A legacy photo-only recipe must not apply a fallback")
} catch ThemeShareError.localPhotos {}

var mixedLocal = orb
mixedLocal.photos?.append("one-local-widget.jpg")
precondition(mixedLocal.shareURL == nil)
do {
    _ = try PlugdTheme.fromShareURL(rawLegacyLink(mixedLocal))
    fatalError("Even partial local artwork must not disappear silently")
} catch ThemeShareError.localPhotos {}

var missing = orb
missing.photos = ["b:absent-on-recipient"]
do {
    _ = try PlugdTheme.fromShareURL(rawLegacyLink(missing))
    fatalError("Missing bundled artwork must not render unrelated fallback art")
} catch ThemeShareError.missingBundledArt {}

var missingIcons = orb
missingIcons.iconsFrom = "nonexistent"
do {
    _ = try PlugdTheme.fromShareURL(rawLegacyLink(missingIcons))
    fatalError("Missing borrowed icons must not silently fall back")
} catch ThemeShareError.missingBundledArt {}

print("Theme sharing: two distinct imported mixes keep their recipe and artwork seed; stock packs survive; local/missing art is refused.")
"""

with tempfile.TemporaryDirectory() as directory:
    swift = Path(directory) / "main.swift"
    executable = Path(directory) / "theme-share-test"
    swift.write_text("import Foundation\n" + styles + "\nstruct PlugdTheme:" + model + "}\n" + share + fixture)
    subprocess.run([os.environ.get("SWIFTC", "swiftc"), "-module-cache-path", str(Path(directory) / "modules"), str(swift), "-o", str(executable)], check=True, cwd=root)
    subprocess.run([str(executable)], check=True, cwd=root)
