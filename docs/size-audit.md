# Bundle size audit (Dec 18)

Measured on `Resources/` (what the app ships), base 07242b34 vs this branch with CI packing applied.

| | Before | After |
|---|---|---|
| Files | 24,864 | 4,208 |
| Bytes (apparent) | 234.6 MB | 230.9 MB |
| On the phone (4 KB blocks) | 287.5 MB | 240.0 MB (**-47.5 MB**) |
| Zipped, ≈ IPA | 237.4 MB | 224.4 MB (**-13.0 MB**) |

The IPA also gets a smaller code signature (`_CodeSignature/CodeResources` lists every file; 20,656 fewer entries). Not measured here.

Per folder before: IconPacks 119.8 MB (20,008 JPEGs), Cutouts 64.0 MB (3,373 WebP), Photos 47.8 MB (413 JPEGs), Glyphs 1.9 MB, Icons3D 1.0 MB.

## What was checked

- **Formats.** Already right: icons are 180 px JPEG q86 (60 pt @3x), photos 720 px wide JPEG, cutouts lossy WebP with alpha, glyphs and 3D icons palette PNGs. No PNG that should be a JPEG. A lossy re-encode (WebP or HEIC for icons, ~25%) would cost quality, so it was not done.
- **Oversized.** Nothing above 3x its biggest use. Icons are 180 px for 60 pt. Wallpapers are 720x1560, *below* a 3x screen (full size downloads on first use). Widget squares are 720 px, under a large widget's 1146 px.
- **Metadata.** No EXIF or ICC in any JPEG, no gAMA/iCCP in any PNG, so stripping changes nothing.
- **Byte-identical duplicates** (sha256): 770 cutouts (3.4 MB, e.g. every theme's `_c16` is the same file) and 51 glyphs (0.1 MB, left alone: tiny, and MaterialIcon loads them by app id).

## What changed

1. **Icon packs → one file per pack** (`tools/pack_iconpacks.py`, run by CI before `xcodegen`). 20,008 loose JPEGs become 164 `.pack` files with the *same bytes*. Each tiny file used a whole 4 KB disk block, so this is ~40 MB on the phone and ~9 MB of zip/signature overhead. The repo keeps the loose JPEGs (generators still write them). CI unpacks again before the screenshot commit. `StockArt.Pack` memory-maps a pack. `IconPack.image` tries the pack first, then loose files.
2. **Cutout duplicates** removed (770 files, 3.38 MB). `Resources/Cutouts/aliases.json` maps each removed name to the kept copy. `StockArt.cutoutURL` follows it, and both `Cutouts.image` and `Cutouts.shared` load through it. Before you run an art tool that reads existing cutouts, run `python3 tools/optimize_assets.py --restore`.
3. **Lossless passes** (`tools/optimize_assets.py`). `jpegtran -optimize` (progressive files stay progressive): 0.67 MB. Pillow PNG re-save: 0.01 MB. Every file was kept only if smaller **and** decoded pixel-identical.
4. **43 unreachable 3D icons deleted** (0.20 MB). The proof:
   - `Resources/Icons3D/<slug>.png` is loaded in one place, `StockArt.icon3D(_:)`.
   - Its only caller is `icon3D(for:)` → `slug(id:name:symbol:)`, which returns only string literals from `byApp`, `byWord` and `bySymbol`, or `"sparkles"`.
   - `grep -rn 'icon3D(' App Shared Widgets` finds no other caller and no string interpolation.
   - So a slug that is not a value in those three maps can never load. All 194 slugs the maps name still exist.
   - Deleted: barber_pole basket battery bell bookmark brain butterfly cactus candle chart_decreasing christmas_tree coat collision cricket_game dna dragon eyes ferris_wheel fox fuel_pump hundred_points link lollipop lotus microscope moai movie_camera mushroom necktie ninja panda printer rainbow satellite ship skull snowman speaking_head telescope tooth umbrella_with_rain_drops unicorn volleyball.

## Checked and kept (reachable)

- **Photos.** `StockArt.themePhotos` lists the whole folder, and every file belongs to a theme id.
- **Cutouts c1–c41.** Every slot number appears in a `Cutouts.image/trimmed` call, or is reached through a variable (`n`, `variant`, `$0`).
- **Glyphs.** Loaded by catalog id with diacritics folded. All but 3 match a catalog id. `pokemonsleep`, `pokemontcgpocket` and `pokemonunite` match "Pokémon …" after folding.
- **Icon packs.** All 122 app ids are in AppCatalog. The exception is `pokemongo`: the catalog id is `pokémongo`, so the old loader never found that icon. The pack reader now folds diacritics, so it loads.

## Image loading

- `PhotoBank` decodes with ImageIO up front (not lazily on the first draw) into an NSCache limited by bytes: 96 MB in the app, 12 MB in widgets.
- `PhotoBank.image(_:maxPixel:)` decodes at tile size, in 256 px steps.
- `ThemeArt` asks for exactly what its frame shows at 3x (×1.65 when PhotoArt zooms in). A grid tile no longer decodes a 2796 px downloaded photo (14 MB) to show a 250 pt card. Exports through `ImageRenderer` still get full resolution because their frame is the screen size.
- The blurred backdrop under the Lock Screen object decodes at 1x.
- A full-size photo download now goes straight to 2796 px, so the whole camera bitmap is never decoded.
- Cost limits were added to the cutout cache (64 MB) and the 3D icon cache (24 MB).
- At launch the current wallpaper decodes on a background queue while the first screen builds. `AppState.init` does nothing else heavy.

Not done:
- Async loading inside grid cells. Views like `ThemesView` call image lookups in `body`. Thumbnails are now small and cached, but the first decode still happens on the main thread.
- Cutouts still load lazily with `UIImage(contentsOfFile:)`, on purpose: the many `Cutouts.image(t, n) != nil` existence checks would otherwise decode art just to test that it exists.
