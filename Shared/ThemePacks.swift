import Foundation

private func T(_ id: String, _ name: String, _ vibe: String, _ p: [String], accent: String, glyph: String,
               icon: IconStyle, wall: WallStyle, charge: ChargeStyle, font: ThemeFont, dark: Bool,
               tags: [String], live: LiveScene? = nil, credit: String? = nil) -> PlugdTheme {
    PlugdTheme(id: id, name: name, vibe: vibe, palette: p, accentHex: accent, glyphHex: glyph,
               iconStyle: icon, wallStyle: wall, chargeStyle: charge, font: font, isDark: dark,
               tags: tags, live: live, credit: credit)
}

extension ThemeLibrary {
    /// Holiday and season themes. All art is drawn in code by Plugd.
    static let seasonal: [PlugdTheme] = [
        // Christmas
        T("northPole", "North Pole", "Snow at midnight, red and pine", ["07140F", "0F2A1E", "C8102E", "F4F1E8"], accent: "E63946", glyph: "F4F1E8",
          icon: .glass, wall: .snow, charge: .liquid, font: .rounded, dark: true, tags: ["Christmas", "Seasonal", "Dark", "Warm"], live: .snowfall),
        T("candyCane", "Candy Cane", "Peppermint stripes on snow", ["FFF7F7", "FFD6DA", "E5383B", "9D0208"], accent: "E5383B", glyph: "FFFFFF",
          icon: .gradient, wall: .snow, charge: .bars, font: .rounded, dark: false, tags: ["Christmas", "Seasonal", "Light", "Warm"], live: .snowfall),
        T("silentNight", "Silent Night", "Deep blue sky, one bright star", ["040814", "0B1A3A", "3557A6", "F7D774"], accent: "F7D774", glyph: "F7E9B8",
          icon: .outline, wall: .stars, charge: .rings, font: .serif, dark: true, tags: ["Christmas", "Seasonal", "Dark", "Cool"], live: .snowfall),
        T("twinkle", "Twinkle Lights", "Warm bulbs on a dark window", ["0C0A09", "1C1917", "F59E0B", "EF4444"], accent: "FBBF24", glyph: "FDE68A",
          icon: .neon, wall: .bokeh, charge: .orb, font: .rounded, dark: true, tags: ["Christmas", "Seasonal", "Dark", "Warm", "Neon"], live: .holidayLights),
        T("gingerbread", "Gingerbread", "Spice cookies and icing", ["2A160C", "5C3317", "C68642", "FFF4E0"], accent: "E8A15A", glyph: "FFF4E0",
          icon: .soft, wall: .bokeh, charge: .digits, font: .rounded, dark: true, tags: ["Christmas", "Seasonal", "Dark", "Warm"], live: .holidayLights),
        T("evergreen", "Evergreen", "A lit tree in a bright room", ["F7F2E6", "E6DCC2", "1B7A55", "0B3D2E"], accent: "1B6B4A", glyph: "0B3D2E",
          icon: .gradient, wall: .snow, charge: .liquid, font: .serif, dark: false, tags: ["Christmas", "Seasonal", "Light"], live: .holidayLights),
        T("frostbite", "Frostbite", "Frost ferns on a dark window", ["0C1116", "252D34", "8EC5E8", "E6F3FB"], accent: "9FD8F5", glyph: "E6F3FB",
          icon: .glass, wall: .snow, charge: .rings, font: .standard, dark: true, tags: ["Christmas", "Seasonal", "Dark", "Cool", "Minimal"], live: .snowfall),

        // New Year
        T("countdown", "Countdown", "Gold sparks at midnight", ["03070F", "0B2440", "D4AF37", "FFF1B8"], accent: "FFD54A", glyph: "FFE9A3",
          icon: .outline, wall: .stars, charge: .digits, font: .standard, dark: true, tags: ["Seasonal", "Dark", "Warm"], live: .fireworks),

        // Valentine's
        T("loveLetter", "Love Letter", "Blush pink and deep rose", ["FFF1F2", "FECDD3", "FB7185", "9F1239"], accent: "E11D48", glyph: "9F1239",
          icon: .soft, wall: .orbs, charge: .orb, font: .serif, dark: false, tags: ["Seasonal", "Light", "Soft", "Warm"], live: .hearts),
        T("crush", "Crush", "Hot pink glow after dark", ["14030B", "3B0A21", "FF2E88", "FF9EC7"], accent: "FF2E88", glyph: "FF9EC7",
          icon: .neon, wall: .bokeh, charge: .liquid, font: .rounded, dark: true, tags: ["Seasonal", "Dark", "Neon", "Warm"], live: .hearts),

        // Spring
        T("bloom", "Bloom", "Red tulips, deep green", ["14201B", "3A2626", "E2343F", "FFB4A8"], accent: "FF5A5F", glyph: "FFE3DE",
          icon: .soft, wall: .orbs, charge: .orb, font: .rounded, dark: true, tags: ["Seasonal", "Dark", "Warm"], live: .petals),
        T("rainyDay", "Rainy Day", "Grey glass, slow drops", ["0B0C0D", "202320", "4E5650", "C2CCC4"], accent: "9FC3D9", glyph: "D5E4F2",
          icon: .glass, wall: .waves, charge: .liquid, font: .standard, dark: true, tags: ["Seasonal", "Dark", "Cool", "Minimal"], live: .rain),

        // Summer
        T("poolDay", "Pool Day", "Bright water, hot sun", ["032628", "0A5557", "2FB5B5", "E6FBFF"], accent: "FFC94D", glyph: "FFFFFF",
          icon: .gradient, wall: .waves, charge: .liquid, font: .rounded, dark: true, tags: ["Seasonal", "Dark", "Cool"], live: .liquid),
        T("tropical", "Tropical", "White sand, lagoon water", ["FFF8EA", "F6E2B8", "2EC4B6", "0B5D52"], accent: "0B7A6B", glyph: "0B5D52",
          icon: .gradient, wall: .dusk, charge: .bars, font: .rounded, dark: false, tags: ["Seasonal", "Light", "Warm"], live: .liquid),
        T("goldenHour", "Golden Hour", "Late sun on the coast", ["FFE9D2", "F9B98F", "E07A5F", "5A2633"], accent: "B4472F", glyph: "5A2633",
          icon: .gradient, wall: .dusk, charge: .orb, font: .serif, dark: false, tags: ["Seasonal", "Light", "Warm"], live: .embers),

        // Autumn
        T("harvest", "Harvest", "Pumpkin, wheat and wool", ["1E120A", "4A2C17", "D97706", "FCD9A5"], accent: "F59E0B", glyph: "FCE7C8",
          icon: .soft, wall: .waves, charge: .digits, font: .serif, dark: true, tags: ["Seasonal", "Dark", "Warm"], live: .leaves),
        T("maple", "Maple", "Red leaves on cool air", ["1A0907", "4E140E", "D7633C", "FFC9A0"], accent: "FF7A3D", glyph: "FFE6D5",
          icon: .soft, wall: .orbs, charge: .bars, font: .rounded, dark: true, tags: ["Seasonal", "Dark", "Warm"], live: .leaves),

        // Halloween
        T("pumpkinNight", "Pumpkin Night", "Orange glow, black sky", ["080605", "1A0F06", "FF7518", "FFB347"], accent: "FF7518", glyph: "FFB347",
          icon: .neon, wall: .stars, charge: .orb, font: .rounded, dark: true, tags: ["Seasonal", "Dark", "Warm", "Neon"], live: .embers),
        T("haunt", "Haunt", "Fog in the pines, slime green", ["0D0F0B", "262A21", "5B6150", "C9CDB8"], accent: "9EF01A", glyph: "C77DFF",
          icon: .neon, wall: .aurora, charge: .liquid, font: .mono, dark: true, tags: ["Seasonal", "Dark", "Neon"], live: .fireflies),

        // Everyday cool
        T("tokyoNeon", "City Neon", "Wet streets and signs", ["05040A", "140F2D", "FF2A6D", "05D9E8"], accent: "05D9E8", glyph: "FF8FB3",
          icon: .neon, wall: .grid, charge: .bars, font: .mono, dark: true, tags: ["Dark", "Neon", "Cool"], live: .rain),
        T("deepSpace", "Deep Space", "Stars, dust and violet", ["010104", "0B0B24", "5B4BDB", "C9C3FF"], accent: "8B7CFF", glyph: "DAD5FF",
          icon: .glass, wall: .stars, charge: .rings, font: .standard, dark: true, tags: ["Dark", "Cool", "Minimal"], live: .starfield),
        T("lavaLamp", "Lava Lamp", "Blue wax in a glass lamp", ["EAF2F8", "B9D6EC", "1E88E5", "0B2E66"], accent: "1565C0", glyph: "0B2E66",
          icon: .gradient, wall: .orbs, charge: .orb, font: .rounded, dark: false, tags: ["Light", "Cool"], live: .lava),
        T("campfire", "Campfire", "Sparks over pine", ["0B0704", "26160B", "E85D04", "FFBA08"], accent: "FFBA08", glyph: "FFE6A7",
          icon: .soft, wall: .dusk, charge: .bars, font: .serif, dark: true, tags: ["Dark", "Warm"], live: .embers),
    ]

    /// Illustrated themes, including original bundled art.
    static let art: [PlugdTheme] = [
        T("signalCoast", "Signal Coast", "Amber lighthouse over slate-blue water", ["08121C", "142A37", "334854", "C58E66"], accent: "FFD182", glyph: "F0D09D",
          icon: .theme, wall: .waves, charge: .object, font: .serif, dark: true, tags: ["Art", "Nature", "Dark", "Cool", "Minimal"], live: .liquid,
          credit: "Original Plugd illustration"),
        T("kilnCourt", "Kiln Court", "Apricot plaster, olive branches and fired clay", ["FFF3DC", "EED3B9", "D5987C", "315762"], accent: "8F493C", glyph: "2A4C58",
          icon: .theme, wall: .minimal, charge: .glass, font: .serif, dark: false, tags: ["Art", "Light", "Warm", "Minimal"], live: .leaves,
          credit: "Original Plugd illustration"),
        T("lastTram", "Last Tram", "Rainlit rails, amber windows", ["081525", "132942", "315474", "81ACC5"], accent: "F3BD82", glyph: "E4F2FF",
          icon: .theme, wall: .dusk, charge: .glass, font: .standard, dark: true, tags: ["Art", "City", "Dark", "Cool", "Minimal"], live: .rain,
          credit: "Original Plugd artwork (AI-assisted)"),
        T("citrusHour", "Citrus Hour", "Lemon-yellow breakfast ware in warm morning light", ["F8F0D9", "EAD9AB", "E4BB38", "344323"], accent: "535C2E", glyph: "344323",
          icon: .theme, wall: .minimal, charge: .object, font: .rounded, dark: false, tags: ["Art", "Light", "Warm", "Minimal"], live: .liquid,
          credit: "Original Plugd art"),
        T("heroSplash", "Hero Splash", "Comic panels, big POW energy", ["0B1F4D", "1D4ED8", "FACC15", "FDE68A"], accent: "EF4444", glyph: "FFFFFF",
          icon: .comic, wall: .comic, charge: .orb, font: .rounded, dark: true, tags: ["Comic", "Art", "Dark", "Warm"], live: .fireworks),
        T("villainHour", "Villain Hour", "Storm-blue menace, toxic green", ["040A1C", "0E2654", "3D6FD6", "CFE3FF"], accent: "84CC16", glyph: "FFFFFF",
          icon: .comic, wall: .comic, charge: .liquid, font: .rounded, dark: true, tags: ["Comic", "Art", "Dark", "Neon"], live: .lava),
        T("popArt", "Pop Art", "Spray paint on red brick", ["1A0F11", "4A1E26", "FF4FA3", "FFD400"], accent: "FFD400", glyph: "FFFFFF",
          icon: .comic, wall: .comic, charge: .bars, font: .rounded, dark: true, tags: ["Comic", "Art", "Dark", "Warm"], live: .hearts),
        T("blockBuilder", "Block Builder", "Grass blocks and blue sky", ["BFE6FF", "7CC6F2", "8B5A2B", "6BBF3A"], accent: "3E8E1E", glyph: "FFFFFF",
          icon: .blocky, wall: .blocks, charge: .bars, font: .mono, dark: false, tags: ["Gaming", "Art", "Light"], live: .starfield),
        T("blockNight", "Block Night", "Blocky world after dark", ["060B1A", "142347", "4B3621", "3FA34D"], accent: "3FA34D", glyph: "FFFFFF",
          icon: .blocky, wall: .blocks, charge: .bars, font: .mono, dark: true, tags: ["Gaming", "Art", "Dark"], live: .starfield),
        T("toyBox", "Toy Box", "Wooden blocks on the workbench", ["1C1109", "4A2E18", "C8864A", "7FD1C7"], accent: "FF5A4E", glyph: "FFF4E0",
          icon: .blocky, wall: .blocks, charge: .bars, font: .rounded, dark: true, tags: ["Gaming", "Art", "Dark", "Warm"], live: .fireworks),
        T("pixelQuest", "Pixel Quest", "8-bit sunset adventure", ["120E2E", "3B1F6B", "E85D75", "FFD166"], accent: "FF8C42", glyph: "FFFFFF",
          icon: .pixel, wall: .pixel, charge: .bars, font: .mono, dark: true, tags: ["Gaming", "Art", "Dark", "Warm"], live: .starfield),
        T("arcade", "Arcade", "Coin-op glow, scanlines", ["05010F", "1A0B3D", "00F0FF", "FF00E5"], accent: "FFF200", glyph: "00F0FF",
          icon: .pixel, wall: .pixel, charge: .bars, font: .mono, dark: true, tags: ["Gaming", "Art", "Dark", "Neon"], live: .starfield),
        T("handheldGreen", "Handheld Green", "Four shades of retro green", ["0F380F", "306230", "8BAC0F", "9BBC0F"], accent: "9BBC0F", glyph: "0F380F",
          icon: .pixel, wall: .pixel, charge: .digits, font: .mono, dark: true, tags: ["Gaming", "Art", "Minimal"], live: .rain),
        T("brainrot", "Brainrot", "Maximum chaos, zero thoughts", ["1A0033", "7B2FF7", "F72585", "FFEA00"], accent: "00F5D4", glyph: "FFFFFF",
          icon: .sticker, wall: .chaos, charge: .bars, font: .rounded, dark: true, tags: ["Memes", "Art", "Dark", "Neon"], live: .hearts),
        T("auraFarm", "Aura Farm", "+9999 aura, locked in", ["0E0508", "3C1420", "B8404A", "F4A592"], accent: "FFD166", glyph: "FFFFFF",
          icon: .sticker, wall: .chaos, charge: .digits, font: .standard, dark: true, tags: ["Memes", "Art", "Dark", "Warm"], live: .embers),
        T("stickerBomb", "Sticker Bomb", "Confetti on periwinkle", ["ECEEFF", "9AA6E8", "F72585", "4B0F8A"], accent: "C8106A", glyph: "4B0F8A",
          icon: .sticker, wall: .chaos, charge: .orb, font: .rounded, dark: false, tags: ["Memes", "Art", "Light", "Cool"], live: .hearts),
        T("sketchbook", "Sketchbook", "Pen doodles on lined paper", ["FBF8EF", "F1ECDD", "9BB7D4", "1E3A5F"], accent: "E4572E", glyph: "1E3A5F",
          icon: .doodle, wall: .doodle, charge: .digits, font: .serif, dark: false, tags: ["Art", "Light", "Minimal"], live: .petals),
        T("chalkboard", "Chalkboard", "Chalk on slate", ["26282A", "3D4043", "8A8D90", "F4F1E8"], accent: "FFD166", glyph: "F4F1E8",
          icon: .doodle, wall: .doodle, charge: .digits, font: .rounded, dark: true, tags: ["Art", "Dark", "Minimal"], live: .snowfall),
    ]

    /// Palettes from popular open-source color schemes (all MIT licensed), turned into full phone themes.
    static let openSource: [PlugdTheme] = [
        T("dracula", "Dracula", "Purple night, pastel neon", ["282A36", "44475A", "BD93F9", "FF79C6"], accent: "BD93F9", glyph: "F8F8F2",
          icon: .glass, wall: .mesh, charge: .liquid, font: .mono, dark: true, tags: ["Open source", "Dark", "Neon"], live: .liquid,
          credit: "Palette: Dracula Theme, MIT License"),
        T("nord", "Nord", "Arctic blue, quiet frost", ["2E3440", "3B4252", "5E81AC", "88C0D0"], accent: "88C0D0", glyph: "ECEFF4",
          icon: .soft, wall: .aurora, charge: .rings, font: .standard, dark: true, tags: ["Open source", "Dark", "Cool", "Minimal"], live: .aurora,
          credit: "Palette: Nord by Arctic Ice Studio, MIT License"),
        T("catppuccin", "Catppuccin Mocha", "Soft pastels on warm dark", ["1E1E2E", "313244", "CBA6F7", "F5C2E7"], accent: "CBA6F7", glyph: "CDD6F4",
          icon: .soft, wall: .mesh, charge: .orb, font: .rounded, dark: true, tags: ["Open source", "Dark", "Soft"], live: .lava,
          credit: "Palette: Catppuccin, MIT License"),
        T("catppuccinLatte", "Catppuccin Latte", "Pastels on cream", ["EFF1F5", "DCE0E8", "EA76CB", "8839EF"], accent: "8839EF", glyph: "4C4F69",
          icon: .soft, wall: .orbs, charge: .orb, font: .rounded, dark: false, tags: ["Open source", "Light", "Soft"], live: .petals,
          credit: "Palette: Catppuccin, MIT License"),
        T("gruvbox", "Gruvbox", "Retro warm, earthy", ["282828", "3C3836", "D65D0E", "FABD2F"], accent: "FABD2F", glyph: "EBDBB2",
          icon: .outline, wall: .dusk, charge: .digits, font: .mono, dark: true, tags: ["Open source", "Dark", "Warm"], live: .embers,
          credit: "Palette: gruvbox by Pavel Pertsev, MIT License"),
        T("tokyoNight", "Tokyo Night", "Rainy alley, late lamps", ["1A1B26", "24283B", "7AA2F7", "BB9AF7"], accent: "7AA2F7", glyph: "C0CAF5",
          icon: .glass, wall: .grid, charge: .bars, font: .mono, dark: true, tags: ["Open source", "Dark", "Cool", "Neon"], live: .rain,
          credit: "Palette: Tokyo Night by enkia, MIT License"),
        T("rosePine", "Rosé Pine", "Soho vibes, muted rose", ["191724", "26233A", "EB6F92", "C4A7E7"], accent: "EBBCBA", glyph: "E0DEF4",
          icon: .soft, wall: .aurora, charge: .orb, font: .serif, dark: true, tags: ["Open source", "Dark", "Soft"], live: .fireflies,
          credit: "Palette: Rosé Pine, MIT License"),
        T("rosePineDawn", "Rosé Pine Dawn", "Morning rose on linen", ["FAF4ED", "F2E9E1", "D7827E", "286983"], accent: "B4637A", glyph: "575279",
          icon: .outline, wall: .minimal, charge: .digits, font: .serif, dark: false, tags: ["Open source", "Light", "Soft", "Minimal"], live: .petals,
          credit: "Palette: Rosé Pine, MIT License"),
        T("solarized", "Solarized", "Classic teal and amber", ["002B36", "073642", "268BD2", "B58900"], accent: "2AA198", glyph: "EEE8D5",
          icon: .mono, wall: .waves, charge: .rings, font: .mono, dark: true, tags: ["Open source", "Dark", "Cool"], live: .liquid,
          credit: "Palette: Solarized by Ethan Schoonover, MIT License"),
        T("everforest", "Everforest", "Green and soft, easy on eyes", ["2D353B", "343F44", "A7C080", "DBBC7F"], accent: "A7C080", glyph: "D3C6AA",
          icon: .soft, wall: .waves, charge: .liquid, font: .rounded, dark: true, tags: ["Open source", "Dark", "Soft"], live: .fireflies,
          credit: "Palette: Everforest by sainnhe, MIT License"),
        T("kanagawa", "Kanagawa", "Ink wave and sakura", ["1F1F28", "223249", "7E9CD8", "D27E99"], accent: "E6C384", glyph: "DCD7BA",
          icon: .outline, wall: .waves, charge: .digits, font: .serif, dark: true, tags: ["Open source", "Dark", "Cool"], live: .petals,
          credit: "Palette: kanagawa.nvim by rebelot, MIT License"),
        T("synthwave84", "Synthwave '84", "Coral sun, chrome night", ["241B2F", "2A2139", "F97E72", "FEDE5D"], accent: "F97E72", glyph: "FEDE5D",
          icon: .neon, wall: .grid, charge: .bars, font: .mono, dark: true, tags: ["Open source", "Dark", "Neon"], live: .starfield,
          credit: "Palette: SynthWave '84 by Robb Owen, MIT License"),
        T("oneDark", "One Dark", "The coder's classic", ["21252B", "282C34", "61AFEF", "C678DD"], accent: "61AFEF", glyph: "ABB2BF",
          icon: .mono, wall: .minimal, charge: .rings, font: .mono, dark: true, tags: ["Open source", "Dark", "Minimal"], live: .starfield,
          credit: "Palette: Atom One Dark, MIT License"),
        T("nightOwl", "Night Owl", "Midnight blue for late work", ["011627", "0B2942", "82AAFF", "C792EA"], accent: "7FDBCA", glyph: "D6DEEB",
          icon: .glass, wall: .stars, charge: .liquid, font: .mono, dark: true, tags: ["Open source", "Dark", "Cool"], live: .aurora,
          credit: "Palette: Night Owl by Sarah Drasner, MIT License"),
    ]

    /// Photo-first themes: real places and textures. Their wallpapers come from free photos.
    static let places: [PlugdTheme] = [
        T("skiLodge", "Ski Lodge", "Snowed-in cabin, fire inside", ["12161B", "3A3F46", "9CA3AB", "EEF1F4"], accent: "E8A35A", glyph: "FFF6EA",
          icon: .real3D, wall: .snow, charge: .liquid, font: .rounded, dark: true, tags: ["Christmas", "Winter", "Dark", "Warm"], live: .snowfall),
        T("citySnow", "City Snow", "Snow on lit streets", ["0A141C", "1A2C35", "78949B", "F2F6F8"], accent: "7FC4E8", glyph: "FFFFFF",
          icon: .real3D, wall: .snow, charge: .rings, font: .standard, dark: true, tags: ["Christmas", "Winter", "City", "Dark", "Cool"], live: .snowfall),
        T("hotCocoa", "Hot Cocoa", "Marshmallows and steam", ["1E120C", "4A2C1E", "B8865B", "F6EBDD"], accent: "E9C29B", glyph: "FFF8F0",
          icon: .real3D, wall: .bokeh, charge: .liquid, font: .rounded, dark: true, tags: ["Christmas", "Winter", "Cozy", "Warm"], live: .holidayLights),
        T("sakuraNight", "Sakura Night", "Lanterns under blossoms", ["120A14", "3A1830", "FF8FB8", "FFE3EE"], accent: "FF8FB8", glyph: "FFFFFF",
          icon: .real3D, wall: .bokeh, charge: .orb, font: .serif, dark: true, tags: ["Nature", "Dark", "Warm"], live: .petals),
        T("desertNight", "Desert Night", "Dunes under the Milky Way", ["05070F", "1A1D33", "C9A27A", "E8E4F5"], accent: "E0B788", glyph: "FFFFFF",
          icon: .real3D, wall: .stars, charge: .rings, font: .standard, dark: true, tags: ["Space", "Nature", "Dark"], live: .starfield),
        T("volcano", "Volcano", "Lava rivers, black rock", ["0A0B12", "23253A", "E75F40", "FFB347"], accent: "FF5A1F", glyph: "FFFFFF",
          icon: .real3D, wall: .dusk, charge: .liquid, font: .standard, dark: true, tags: ["Nature", "Dark", "Warm"], live: .embers),
        T("thunder", "Thunder", "Storm light over the plains", ["0A0712", "2A1C3A", "9A72C2", "E6DCF5"], accent: "C9A8FF", glyph: "FFFFFF",
          icon: .real3D, wall: .dusk, charge: .bars, font: .standard, dark: true, tags: ["Nature", "Dark", "Cool"], live: .rain),
        T("jellyfish", "Jellyfish", "Glass bells in the dark", ["000000", "0A1624", "5E8FB0", "E8F4FF"], accent: "A8DCFF", glyph: "FFFFFF",
          icon: .real3D, wall: .bokeh, charge: .orb, font: .rounded, dark: true, tags: ["Nature", "Dark", "Cool"], live: .fireflies),
        T("lightTrails", "Light Trails", "Night traffic at speed", ["06060A", "1A1426", "FF3D6E", "FFC24A"], accent: "FF3D6E", glyph: "FFFFFF",
          icon: .real3D, wall: .bokeh, charge: .bars, font: .mono, dark: true, tags: ["City", "Dark", "Neon"], live: .rain),
        T("koiPond", "Koi Pond", "Orange fish, still water", ["0A1A1A", "123A36", "FF8A3D", "F2F0E6"], accent: "FF8A3D", glyph: "FFFFFF",
          icon: .real3D, wall: .waves, charge: .liquid, font: .serif, dark: true, tags: ["Nature", "Calm", "Warm"], live: .leaves),
        T("alpine", "Alpine", "Peaks above the clouds", ["0F1A2A", "3B5675", "C9DCEB", "FFFFFF"], accent: "6FA8DC", glyph: "FFFFFF",
          icon: .real3D, wall: .minimal, charge: .rings, font: .standard, dark: true, tags: ["Nature", "Winter", "Dark", "Cool"], live: .snowfall),
        T("rainforest", "Rainforest", "Wet leaves and mist", ["06140C", "12331F", "3FA66B", "D9F2E1"], accent: "4CC38A", glyph: "FFFFFF",
          icon: .real3D, wall: .waves, charge: .liquid, font: .rounded, dark: true, tags: ["Nature", "Calm", "Dark"], live: .rain),
        T("milkyWay", "Milky Way", "The galaxy core, overhead", ["03040A", "151530", "8C7CFF", "F2D4A8"], accent: "B3A6FF", glyph: "FFFFFF",
          icon: .real3D, wall: .stars, charge: .orb, font: .standard, dark: true, tags: ["Space", "Dark", "Cool"], live: .starfield),
        T("carbon", "Carbon", "Black fiber and chrome", ["050505", "17181A", "7A7F87", "E5E7EB"], accent: "E5E7EB", glyph: "FFFFFF",
          icon: .real3D, wall: .minimal, charge: .digits, font: .mono, dark: true, tags: ["Minimal", "Dark"], live: .rain),
    ]

}
