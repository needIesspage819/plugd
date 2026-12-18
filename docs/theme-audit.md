# Theme audit (Dec 18)

How: each wallpaper sampled with PIL (k-means colours, mean luminance), compared with c0/c1/accent and light/dark; WCAG contrast of text on c0 and accent on c0; pairwise palette distance for twins; icon packs viewed as contact sheets.

| Theme | Mode | Photo lum | Status |
|---|---|---|---|
| Neon Volt (`neonVolt`) | Dark | 0.044 | OK |
| Midnight Glass (`midnightGlass`) | Dark | 0.039 | OK |
| Sunset Drive (`sunsetDrive`) | Dark | 0.354 | Palette purple/orange -> pink dusk (photo is a snowy road at pink dusk); material pack neon -> pastel enamel; photo icons rose |
| Matcha (`matcha`) | Light | 0.311 | OK |
| Cherry Blossom (`cherryBlossom`) | Light | 0.256 | OK |
| Ocean Deep (`oceanDeep`) | Dark | 0.037 | OK |
| Mono Noir (`monoNoir`) | Dark | 0.304 | OK |
| Paper White (`paperWhite`) | Light | 0.706 | OK |
| Vaporwave (`vaporwave`) | Dark | 0.075 | Vibe text fixed (no grid in photo); chrome pack instead of a Tokyo Neon clone |
| Ember (`ember`) | Dark | 0.027 | OK |
| Borealis (`borealis`) | Dark | 0.065 | OK |
| Lavender Haze (`lavenderHaze`) | Light | 0.398 | OK |
| Gold Rush (`goldRush`) | Dark | 0.288 | Palette -> dune gold (photo is dunes, was flat black) |
| Forest (`forest`) | Dark | 0.145 | OK |
| Candy Pop (`candyPop`) | Light | 0.578 | Accent darkened, 2.8 -> 4.0 contrast on base |
| Cyber Red (`cyberRed`) | Dark | 0.016 | OK |
| Arctic (`arctic`) | Light | 0.467 | OK |
| Espresso (`espresso`) | Dark | 0.216 | OK |
| North Pole (`northPole`) | Dark | 0.042 | OK |
| Candy Cane (`candyCane`) | Light | 0.279 | OK |
| Silent Night (`silentNight`) | Dark | 0.026 | OK |
| Twinkle Lights (`twinkle`) | Dark | 0.076 | OK |
| Gingerbread (`gingerbread`) | Dark | 0.175 | OK |
| Evergreen (`evergreen`) | Dark | 0.351 | Open: dark UI over a bright indoor tree photo |
| Frostbite (`frostbite`) | Dark | 0.17 | Light -> dark (photo is dark frost); ice palette; was a twin of Arctic |
| Countdown (`countdown`) | Dark | 0.099 | Base -> midnight navy (photo sky); was same black/gold as Gold Rush |
| Love Letter (`loveLetter`) | Light | 0.468 | OK |
| Crush (`crush`) | Dark | 0.087 | OK |
| Bloom (`bloom`) | Dark | 0.16 | Light pastel -> dark red tulips (photo); felt-tulip material pack |
| Rainy Day (`rainyDay`) | Dark | 0.036 | Graphite palette (photo); was a twin of Midnight Glass |
| Pool Day (`poolDay`) | Dark | 0.156 | Light -> dark teal (photo is deep pool water) |
| Tropical (`tropical`) | Dark | 0.291 | Open: dark UI over a bright beach photo (fine with label pills) |
| Golden Hour (`goldenHour`) | Light | 0.494 | Dark -> light peach (photo is a bright sunset sky) |
| Harvest (`harvest`) | Dark | 0.246 | OK |
| Maple (`maple`) | Dark | 0.108 | Light -> dark red (photo is dark leaves); gold photo icons (carved logos sank) |
| Pumpkin Night (`pumpkinNight`) | Dark | 0.151 | OK |
| Haunt (`haunt`) | Dark | 0.209 | Purple -> fog greys (photo has no purple); was a twin of Villain Hour |
| City Neon (`tokyoNeon`) | Dark | 0.049 | OK |
| Deep Space (`deepSpace`) | Dark | 0.129 | OK |
| Lava Lamp (`lavaLamp`) | Light | 0.373 | Red wax -> blue lamp, light (photo is a blue lamp); blue ember pack |
| Campfire (`campfire`) | Dark | 0.144 | OK |
| Hero Splash (`heroSplash`) | Dark | 0.118 | OK |
| Villain Hour (`villainHour`) | Dark | 0.128 | Purple -> storm blue (photo is blue lightning), keeps toxic green |
| Pop Art (`popArt`) | Dark | 0.107 | Light -> dark brick red (photo is a dark graffiti wall) |
| Block Builder (`blockBuilder`) | Light | 0.247 | Accent darkened, 1.9 -> 3.1 contrast |
| Block Night (`blockNight`) | - | - | Open: no photos, hidden from gallery |
| Toy Box (`toyBox`) | Dark | 0.105 | Light -> dark wood (photo is wooden blocks) with toy red and teal paint; wood plate pack |
| Pixel Quest (`pixelQuest`) | Dark | 0.201 | OK |
| Arcade (`arcade`) | Dark | 0.091 | OK |
| Handheld Green (`handheldGreen`) | Dark | 0.048 | OK |
| Brainrot (`brainrot`) | Dark | 0.059 | OK |
| Aura Farm (`auraFarm`) | Dark | 0.15 | Mono -> crimson dusk + gold (photo is red sky); was a twin of Mono Noir/Carbon |
| Sticker Bomb (`stickerBomb`) | Light | 0.327 | Base pink -> periwinkle (photo); accent contrast 3.2 -> 4.9 |
| Sketchbook (`sketchbook`) | Light | 0.264 | OK |
| Chalkboard (`chalkboard`) | Dark | 0.226 | Green slate -> grey slate (photo) |
| Dracula (`dracula`) | Dark | 0.018 | OK |
| Nord (`nord`) | Dark | 0.347 | OK |
| Catppuccin Mocha (`catppuccin`) | Dark | 0.163 | OK |
| Catppuccin Latte (`catppuccinLatte`) | Light | 0.118 | Open: official light palette, but photo is dark (needs a lighter wallpaper) |
| Gruvbox (`gruvbox`) | Dark | 0.089 | Wood pack instead of code-editor pack |
| Tokyo Night (`tokyoNight`) | Dark | 0.078 | Vibe text fixed (photo is a lamp-lit alley); neon-blue pack instead of the 10th code-editor pack |
| Rosé Pine (`rosePine`) | Dark | 0.16 | Felt-stitch pack instead of code-editor pack |
| Rosé Pine Dawn (`rosePineDawn`) | Light | 0.19 | Open: official light palette, but photo is dark-ish |
| Solarized (`solarized`) | Dark | 0.344 | OK |
| Everforest (`everforest`) | Dark | 0.049 | OK |
| Kanagawa (`kanagawa`) | Dark | 0.29 | OK |
| Synthwave '84 (`synthwave84`) | Dark | 0.131 | OK |
| One Dark (`oneDark`) | Dark | 0.126 | OK |
| Night Owl (`nightOwl`) | Dark | 0.196 | OK |
| Ski Lodge (`skiLodge`) | Dark | 0.392 | Snowy greys + fire accent (photo is grey snow day); was a twin of Gingerbread |
| City Snow (`citySnow`) | Dark | 0.131 | Periwinkle -> teal blue (photo); was a twin of Thunder |
| Hot Cocoa (`hotCocoa`) | Dark | 0.235 | OK |
| Sakura Night (`sakuraNight`) | Dark | 0.09 | OK |
| Desert Night (`desertNight`) | Dark | 0.052 | OK |
| Volcano (`volcano`) | Dark | 0.253 | Base -> slate night (photo sky); was a twin of Pumpkin Night |
| Thunder (`thunder`) | Dark | 0.16 | Indigo -> storm violet (photo) |
| Jellyfish (`jellyfish`) | Dark | 0.073 | Violet -> ice white/blue (photo); glass-tube pack, frost photo icons; split from Ocean Deep |
| Light Trails (`lightTrails`) | Dark | 0.137 | OK |
| Koi Pond (`koiPond`) | Dark | 0.103 | OK |
| Alpine (`alpine`) | Dark | 0.219 | BUG: light theme on a navy base (black text on navy) -> dark; ink-wash pack |
| Rainforest (`rainforest`) | Dark | 0.261 | OK |
| Milky Way (`milkyWay`) | Dark | 0.034 | OK |
| Carbon (`carbon`) | Dark | 0.076 | OK |

Also: 24 more themes got their own public-domain quote (Shared/Quotes.swift).

Not changed:
- Icon JPGs already q82-86; re-encoding saves only ~4 MB and would add ~120 MB of new blobs to git history, so skipped.
- Widget mix per theme lives in App/Themes/Mocks.swift (not this area). The quote widget shows a small author line under the big quote, which breaks the "no small subtitle" rule.
- Cutouts/widget props for the 25 changed themes rebuilt from the new palettes with tools/arttiles (contact sheet: docs/shots/packs/cutouts-check.jpg). Gold Rush c2/c5/c6/c8 not rebuilt: the dollar-bill source is not in the repo cache.

## Round 2 (Dec 18)

How: contact sheets of every wallpaper with its palette, every photo icon pack, and the preview home/lock shots; the preview object picker ported to Python to list what each theme shows; a test clock drawn over each bright wallpaper in white and in a deep palette colour.

Preview home objects (App/Themes/Mocks.swift):
- 27 themes get hand-picked spots and objects (`ownSpot`/`ownItems`): no fish tank in Thunder or Carbon, no snow window on Volcano or Milky Way, no lava lamp on City Snow (snow globe now), Lava Lamp finally shows a lava lamp.
- "art" removed from the stationery affinity: it is a category tag, and it put sticky notes and checklists on every game and meme theme.
- Weather window follows the theme: snow only on winter themes, storm on Thunder and Villain Hour, rain on the rainy city themes, fog on Haunt/Forest/Solarized/Rosé Pine Dawn, 91° clear on Volcano/desert/beach themes, a night sky on space themes.

Lock Screen clock (`LockClock` in Mocks.swift):
- A deep colour from the theme's palette where the photo is bright behind the clock (17 themes: Paper White, Candy Pop, Nord, Love Letter, Arctic, Lavender Haze, Sunset Drive, Block Builder, Evergreen, Lava Lamp, Catppuccin Mocha, Mono Noir, Matcha, Cherry Blossom, Solarized, Golden Hour, Catppuccin Latte). Alpine and Tropical tested and kept white.
- Clock weight follows the theme font (serif regular, mono medium, rounded heavy, classic bold), so lock screens stop sharing one bold clock.

Palettes:

| Theme | Change | Why |
|---|---|---|
| Evergreen | Dark -> light cream + pine | Photo is a lit tree in a bright room (Round 1 open item) |
| Tropical | Dark -> light sand + lagoon | Bright beach photo (Round 1 open item) |
| Synthwave '84 | Pink/cyan -> official coral F97E72 + yellow FEDE5D | Photo is an orange sunset; still the official palette |
| Ocean Deep | Teal -> navy + violet | Photo is a violet jellyfish in blue water |

Photo icon finishes (tools/iconpacks/make_photo_packs.py, packs rebuilt): Candy Cane white (bulb-dot logos were unreadable), Evergreen gold, Night Owl teal neon (slime sat wrong on owl feathers), Rainforest glass (dark carved logos sank into dark leaves), One Dark blue neon and Midnight Glass frost (flat chrome sank into grey photos), Villain Hour toxic slime (its accent), plus Synthwave '84 and Ocean Deep for their new palettes.

New wallpapers (both CC0, Wikimedia Commons, listed in Resources/Photos/credits.json):
- Golden Hour: "Golden Hour Beach View" by Peyixev92, https://commons.wikimedia.org/w/index.php?curid=163846034 (old one was a near-flat orange gradient).
- Catppuccin Latte: "Crema – Nashville" by Kari Shea (Unsplash), https://commons.wikimedia.org/w/index.php?curid=61714222 (light palette sat on a dark cafe photo; Round 1 open item).
- Full-size cache folder bumped to FullPhotos3 so phones drop cached copies of replaced wallpapers.

CI: preview-home adds thunder, goldenHour, evergreen, synthwave84, oceanDeep, villainHour; preview-lock adds goldenHour, catppuccinLatte, nord.

Still open: Borealis photo icons land on the brown ground strip of its aurora photos; Light Trails wallpaper has a muddy brown sky; Rosé Pine Dawn photo is mid-dark for a light theme. Baked cutouts (window frames, lamp and pot colours) for the 4 retuned palettes were not rebuilt.
