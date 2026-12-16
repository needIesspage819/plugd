import Foundation

enum AppCategory: String, CaseIterable, Identifiable, Codable {
    case popular = "Popular"
    case apple = "Apple"
    case social = "Social"
    case chat = "Chat"
    case video = "Video"
    case music = "Music"
    case shopping = "Shopping"
    case food = "Food"
    case travel = "Travel"
    case money = "Money"
    case work = "Work"
    case google = "Google"
    case games = "Games"
    case health = "Health"
    case creative = "Creative"
    case tools = "Tools"
    case news = "News"
    case school = "School"
    case sports = "Sports"
    case custom = "Mine"
    var id: String { rawValue }
}

/// An app Plugd can make a themed icon for. The icon opens the app by its URL scheme.
struct CatalogApp: Identifiable, Hashable, Codable {
    var id: String
    var name: String
    var url: String
    var symbol: String
    var category: AppCategory
    var brandHex: String
    var popular: Bool = false

    var initial: String { String(name.prefix(1)).uppercased() }
}

private func A(_ name: String, _ url: String, _ symbol: String, _ cat: AppCategory, _ hex: String, pop: Bool = false) -> CatalogApp {
    let id = name.lowercased().filter { $0.isLetter || $0.isNumber }
    return CatalogApp(id: id, name: name, url: url, symbol: symbol, category: cat, brandHex: hex, popular: pop)
}

enum AppCatalog {
    /// Plugd itself comes first so your theme can include it.
    static let all: [CatalogApp] = [
        A("Plugd", "plugd://", "bolt.fill", .tools, "7CFF4F", pop: true),

        // Apple
        A("Phone", "mobilephone://", "phone.fill", .apple, "34C759", pop: true),
        A("Messages", "sms://", "message.fill", .apple, "34C759", pop: true),
        A("FaceTime", "facetime://", "video.fill", .apple, "34C759"),
        A("Mail", "message://", "envelope.fill", .apple, "1E88E5", pop: true),
        A("Safari", "x-web-search://", "safari.fill", .apple, "1E88E5", pop: true),
        A("Photos", "photos-redirect://", "photo.on.rectangle", .apple, "FF9500", pop: true),
        A("Camera", "camera://", "camera.fill", .apple, "8E8E93", pop: true),
        A("Settings", "App-prefs:", "gearshape.fill", .apple, "8E8E93", pop: true),
        A("Calendar", "calshow://", "calendar", .apple, "FF3B30", pop: true),
        A("Clock", "clock-alarm://", "alarm.fill", .apple, "1C1C1E", pop: true),
        A("Weather", "weather://", "cloud.sun.fill", .apple, "4A90E2", pop: true),
        A("Notes", "mobilenotes://", "note.text", .apple, "FFCC00", pop: true),
        A("Reminders", "x-apple-reminderkit://", "checklist", .apple, "FF9500"),
        A("Maps", "maps://", "map.fill", .apple, "34C759", pop: true),
        A("Music", "music://", "music.note", .apple, "FA2D48", pop: true),
        A("App Store", "itms-apps://", "app.badge.fill", .apple, "0A84FF", pop: true),
        A("Wallet", "shoebox://", "wallet.pass.fill", .apple, "1C1C1E"),
        A("Health", "x-apple-health://", "heart.fill", .apple, "FF2D55"),
        A("Fitness", "fitnessapp://", "figure.run", .apple, "A2FF00"),
        A("Find My", "findmy://", "location.circle.fill", .apple, "34C759"),
        A("Home", "com.apple.home://", "house.fill", .apple, "FF9500"),
        A("Files", "shareddocuments://", "folder.fill", .apple, "0A84FF"),
        A("Shortcuts", "shortcuts://", "square.stack.3d.up.fill", .apple, "5E5CE6"),
        A("Podcasts", "podcasts://", "dot.radiowaves.left.and.right", .apple, "9B59B6"),
        A("Books", "ibooks://", "book.fill", .apple, "FF9500"),
        A("TV", "videos://", "tv.fill", .apple, "1C1C1E"),
        A("News", "applenews://", "newspaper.fill", .apple, "FF3B30"),
        A("Stocks", "stocks://", "chart.line.uptrend.xyaxis", .apple, "1C1C1E"),
        A("Calculator", "calc://", "plus.forwardslash.minus", .apple, "FF9500"),
        A("Translate", "translate://", "character.bubble.fill", .apple, "0A84FF"),
        A("Voice Memos", "voicememos://", "waveform", .apple, "FF3B30"),
        A("Freeform", "freeform://", "scribble.variable", .apple, "0A84FF"),
        A("Measure", "measure://", "ruler.fill", .apple, "1C1C1E"),
        A("Tips", "x-apple-tips://", "lightbulb.fill", .apple, "FFCC00"),
        A("Contacts", "contacts://", "person.crop.circle.fill", .apple, "8E8E93"),

        // Social
        A("Instagram", "instagram://", "camera.circle.fill", .social, "E1306C", pop: true),
        A("TikTok", "snssdk1233://", "music.note.tv.fill", .social, "000000", pop: true),
        A("Snapchat", "snapchat://", "bubble.left.fill", .social, "FFFC00", pop: true),
        A("X", "twitter://", "xmark", .social, "000000", pop: true),
        A("Facebook", "fb://", "f.circle.fill", .social, "1877F2", pop: true),
        A("Threads", "barcelona://", "at", .social, "000000"),
        A("Reddit", "reddit://", "bubble.left.and.bubble.right.fill", .social, "FF4500", pop: true),
        A("Pinterest", "pinterest://", "pin.fill", .social, "E60023", pop: true),
        A("LinkedIn", "linkedin://", "briefcase.fill", .social, "0A66C2"),
        A("Tumblr", "tumblr://", "t.circle.fill", .social, "36465D"),
        A("BeReal", "bereal://", "camera.on.rectangle.fill", .social, "000000"),
        A("Bluesky", "bluesky://", "cloud.fill", .social, "1185FE"),
        A("Lemon8", "lemon8://", "leaf.fill", .social, "F9E900"),
        A("Twitch", "twitch://", "gamecontroller.fill", .social, "9146FF", pop: true),
        A("Tinder", "tinder://", "flame.fill", .social, "FE3C72"),
        A("Hinge", "hinge://", "heart.circle.fill", .social, "000000"),
        A("Bumble", "bumble://", "hexagon.fill", .social, "FFC629"),

        // Chat
        A("WhatsApp", "whatsapp://", "phone.bubble.fill", .chat, "25D366", pop: true),
        A("Messenger", "fb-messenger://", "message.circle.fill", .chat, "0084FF", pop: true),
        A("Discord", "discord://", "headphones", .chat, "5865F2", pop: true),
        A("Telegram", "tg://", "paperplane.fill", .chat, "26A5E4"),
        A("Signal", "sgnl://", "lock.circle.fill", .chat, "3A76F0"),
        A("Slack", "slack://", "number", .chat, "4A154B"),
        A("Microsoft Teams", "msteams://", "person.3.fill", .chat, "6264A7"),
        A("Zoom", "zoomus://", "video.circle.fill", .chat, "2D8CFF"),
        A("GroupMe", "groupme://", "person.2.fill", .chat, "00AFF0"),
        A("LINE", "line://", "bubble.fill", .chat, "06C755"),
        A("WeChat", "weixin://", "bubble.left.and.bubble.right", .chat, "07C160"),
        A("Viber", "viber://", "phone.circle.fill", .chat, "7360F2"),
        A("Kik", "kik://", "k.circle.fill", .chat, "82BC23"),
        A("Skype", "skype://", "s.circle.fill", .chat, "00AFF0"),

        // Video
        A("YouTube", "youtube://", "play.rectangle.fill", .video, "FF0000", pop: true),
        A("Netflix", "nflx://", "n.square.fill", .video, "E50914", pop: true),
        A("Disney+", "disneyplus://", "sparkles.tv.fill", .video, "113CCF"),
        A("Hulu", "hulu://", "h.square.fill", .video, "1CE783"),
        A("Prime Video", "aiv://", "play.tv.fill", .video, "00A8E1"),
        A("Max", "hbomax://", "m.square.fill", .video, "002BE7"),
        A("Peacock", "peacock://", "p.circle.fill", .video, "000000"),
        A("Paramount+", "pplus://", "mountain.2.fill", .video, "0064FF"),
        A("Crunchyroll", "crunchyroll://", "c.circle.fill", .video, "F47521"),
        A("Plex", "plex://", "play.circle.fill", .video, "E5A00D"),
        A("Tubi", "tubi://", "tv.circle.fill", .video, "7408FF"),
        A("Pluto TV", "plutotv://", "globe.americas.fill", .video, "000000"),
        A("Vimeo", "vimeo://", "v.circle.fill", .video, "1AB7EA"),
        A("Kick", "kick://", "k.square.fill", .video, "53FC18"),

        // Music
        A("Spotify", "spotify://", "music.note.list", .music, "1DB954", pop: true),
        A("YouTube Music", "youtubemusic://", "music.note.house.fill", .music, "FF0000"),
        A("SoundCloud", "soundcloud://", "cloud.fill", .music, "FF5500"),
        A("Pandora", "pandora://", "p.square.fill", .music, "3668FF"),
        A("Shazam", "shazam://", "shazam.logo.fill", .music, "0088FF"),
        A("Amazon Music", "amznmp3://", "music.quarternote.3", .music, "25D1DA"),
        A("Tidal", "tidal://", "waveform.circle.fill", .music, "000000"),
        A("Deezer", "deezer://", "music.mic", .music, "A238FF"),
        A("Audible", "audible://", "headphones.circle.fill", .music, "F8991C"),
        A("Pocket Casts", "pktc://", "antenna.radiowaves.left.and.right", .music, "F43E37"),
        A("Overcast", "overcast://", "dot.radiowaves.right", .music, "FC7E0F"),

        // Shopping
        A("Amazon", "com.amazon.mobile.shopping://", "shippingbox.fill", .shopping, "FF9900", pop: true),
        A("eBay", "ebay://", "tag.fill", .shopping, "E53238"),
        A("Target", "target://", "target", .shopping, "CC0000"),
        A("Walmart", "walmart://", "cart.fill", .shopping, "0071CE"),
        A("Etsy", "etsy://", "e.circle.fill", .shopping, "F1641E"),
        A("SHEIN", "shein://", "bag.fill", .shopping, "000000"),
        A("Temu", "temu://", "bag.circle.fill", .shopping, "FB7701"),
        A("Nike", "mynike://", "checkmark", .shopping, "000000"),
        A("StockX", "stockx://", "chart.xyaxis.line", .shopping, "006340"),
        A("Depop", "depop://", "d.circle.fill", .shopping, "FF2300"),
        A("Poshmark", "poshmark://", "hanger", .shopping, "7F0353"),
        A("Mercari", "mercari://", "m.circle.fill", .shopping, "4DC9FF"),
        A("OfferUp", "offerup://", "o.circle.fill", .shopping, "00A87E"),
        A("Best Buy", "bestbuy://", "tag.circle.fill", .shopping, "0046BE"),
        A("Costco", "costco://", "building.2.fill", .shopping, "E31837"),
        A("Home Depot", "homedepot://", "hammer.fill", .shopping, "F96302"),
        A("IKEA", "ikea://", "sofa.fill", .shopping, "0058A3"),
        A("Sephora", "sephora://", "sparkles", .shopping, "000000"),

        // Food
        A("DoorDash", "doordash://", "takeoutbag.and.cup.and.straw.fill", .food, "FF3008", pop: true),
        A("Uber Eats", "ubereats://", "fork.knife", .food, "06C167", pop: true),
        A("Grubhub", "grubhub://", "fork.knife.circle.fill", .food, "FF8000"),
        A("Instacart", "instacart://", "carrot.fill", .food, "43B02A"),
        A("Starbucks", "starbucks://", "cup.and.saucer.fill", .food, "00704A", pop: true),
        A("McDonald's", "mcdmobileapp://", "m.circle", .food, "FFC72C"),
        A("Chipotle", "chipotle://", "flame", .food, "A81612"),
        A("Domino's", "dominos://", "circle.grid.2x2.fill", .food, "006491"),
        A("Taco Bell", "tacobell://", "bell.fill", .food, "702082"),
        A("Chick-fil-A", "chick-fil-a://", "bird.fill", .food, "E51636"),
        A("Dunkin'", "dunkindonuts://", "circle.circle.fill", .food, "FF671F"),
        A("Yelp", "yelp://", "star.bubble.fill", .food, "D32323"),

        // Travel
        A("Uber", "uber://", "car.fill", .travel, "000000", pop: true),
        A("Lyft", "lyft://", "car.side.fill", .travel, "FF00BF"),
        A("Waze", "waze://", "location.north.line.fill", .travel, "33CCFF"),
        A("Airbnb", "airbnb://", "house.lodge.fill", .travel, "FF5A5F"),
        A("Booking.com", "booking://", "bed.double.fill", .travel, "003580"),
        A("Expedia", "expda://", "airplane", .travel, "FFC72C"),
        A("Citymapper", "citymapper://", "tram.fill", .travel, "1DC75E"),
        A("Transit", "transit://", "bus.fill", .travel, "30B566"),
        A("United", "united://", "airplane.circle.fill", .travel, "005DAA"),
        A("Delta", "flydelta://", "triangle.fill", .travel, "E01933"),
        A("American Airlines", "aa://", "airplane.departure", .travel, "0078D2"),
        A("Southwest", "southwest://", "heart.circle", .travel, "304CB2"),
        A("Hopper", "hopper://", "hare.fill", .travel, "FA6866"),

        // Money
        A("Venmo", "venmo://", "dollarsign.circle.fill", .money, "008CFF", pop: true),
        A("Cash App", "squarecash://", "dollarsign.square.fill", .money, "00D632", pop: true),
        A("PayPal", "paypal://", "p.circle", .money, "003087"),
        A("Coinbase", "coinbase://", "bitcoinsign.circle.fill", .money, "0052FF"),
        A("Robinhood", "robinhood://", "leaf.circle.fill", .money, "00C805"),
        A("Chase", "chase://", "building.columns.fill", .money, "117ACA"),
        A("Bank of America", "bofa://", "building.columns", .money, "E31837"),
        A("Capital One", "capitalone://", "creditcard.fill", .money, "004977"),
        A("Wells Fargo", "wellsfargo://", "w.square.fill", .money, "D71E28"),
        A("Amex", "amex://", "creditcard.circle.fill", .money, "006FCF"),
        A("Discover", "discover://", "creditcard", .money, "FF6000"),
        A("Credit Karma", "creditkarma://", "gauge.with.dots.needle.67percent", .money, "008600"),
        A("Revolut", "revolut://", "r.circle.fill", .money, "0075EB"),
        A("Acorns", "acorns://", "leaf.fill", .money, "6CBB3C"),
        A("Zelle", "zelle://", "z.circle.fill", .money, "6D1ED4"),

        // Work
        A("Outlook", "ms-outlook://", "envelope.badge.fill", .work, "0078D4"),
        A("Notion", "notion://", "doc.text.fill", .work, "000000", pop: true),
        A("Microsoft Word", "ms-word://", "w.square", .work, "2B579A"),
        A("Microsoft Excel", "ms-excel://", "tablecells.fill", .work, "217346"),
        A("PowerPoint", "ms-powerpoint://", "rectangle.on.rectangle.angled.fill", .work, "D24726"),
        A("OneNote", "onenote://", "note", .work, "7719AA"),
        A("OneDrive", "ms-onedrive://", "icloud.fill", .work, "0078D4"),
        A("Dropbox", "dbapi-1://", "shippingbox.circle.fill", .work, "0061FF"),
        A("Evernote", "evernote://", "leaf.arrow.triangle.circlepath", .work, "00A82D"),
        A("Todoist", "todoist://", "checkmark.circle.fill", .work, "E44332"),
        A("Trello", "trello://", "rectangle.split.3x1.fill", .work, "0079BF"),
        A("Things", "things:///", "checkmark.square.fill", .work, "4A90E2"),
        A("Obsidian", "obsidian://", "diamond.fill", .work, "7C3AED"),
        A("ChatGPT", "chatgpt://", "sparkle", .work, "10A37F", pop: true),
        A("Claude", "claude://", "asterisk", .work, "D97757", pop: true),
        A("Perplexity", "perplexity://", "sparkle.magnifyingglass", .work, "20808D"),
        A("1Password", "onepassword://", "key.fill", .work, "0572EC"),
        A("Bitwarden", "bitwarden://", "lock.shield.fill", .work, "175DDC"),
        A("GitHub", "github://", "chevron.left.forwardslash.chevron.right", .work, "181717"),
        A("Figma", "figma://", "paintpalette.fill", .work, "F24E1E"),
        A("Canva", "canva://", "paintbrush.pointed.fill", .work, "00C4CC"),
        A("Indeed", "indeed://", "magnifyingglass.circle.fill", .work, "2164F3"),

        // Google
        A("Google", "google://", "magnifyingglass", .google, "4285F4", pop: true),
        A("Chrome", "googlechrome://", "globe", .google, "4285F4", pop: true),
        A("Gmail", "googlegmail://", "envelope.open.fill", .google, "EA4335", pop: true),
        A("Google Maps", "comgooglemaps://", "mappin.and.ellipse", .google, "34A853", pop: true),
        A("Google Drive", "googledrive://", "externaldrive.fill", .google, "FBBC04"),
        A("Google Docs", "googledocs://", "doc.richtext.fill", .google, "4285F4"),
        A("Google Sheets", "googlesheets://", "tablecells", .google, "34A853"),
        A("Google Slides", "googleslides://", "rectangle.fill.on.rectangle.fill", .google, "FBBC04"),
        A("Google Calendar", "googlecalendar://", "calendar.circle.fill", .google, "4285F4"),
        A("Google Photos", "googlephotos://", "photo.stack.fill", .google, "FBBC04"),
        A("Google Translate", "googletranslate://", "character.book.closed.fill", .google, "4285F4"),
        A("Google Meet", "googlemeet://", "video.badge.waveform.fill", .google, "00897B"),
        A("Google Home", "googlehome://", "homekit", .google, "4285F4"),
        A("Gemini", "googlegemini://", "sparkles", .google, "8E75B2"),
        A("Firefox", "firefox://", "flame.circle.fill", .google, "FF7139"),
        A("Edge", "microsoft-edge://", "e.square.fill", .google, "0078D7"),
        A("Brave", "brave://", "shield.lefthalf.filled", .google, "FB542B"),
        A("DuckDuckGo", "ddgQuickLink://", "magnifyingglass.circle", .google, "DE5833"),

        // Games
        A("Roblox", "roblox://", "square.on.square.squareshape.controlhandles", .games, "000000", pop: true),
        A("Minecraft", "minecraft://", "cube.fill", .games, "62B47A", pop: true),
        A("Fortnite", "fortnite://", "scope", .games, "8B5CF6"),
        A("Clash Royale", "clashroyale://", "crown.fill", .games, "1F5FA8"),
        A("Clash of Clans", "clashofclans://", "shield.fill", .games, "E8B923"),
        A("Brawl Stars", "brawlstars://", "star.fill", .games, "FFB800"),
        A("Pokémon GO", "pokemongo://", "circle.lefthalf.filled", .games, "E3350D"),
        A("Chess.com", "chesscom://", "crown", .games, "81B64C"),
        A("Steam", "steam://", "gamecontroller", .games, "171A21"),
        A("Xbox", "xbox://", "xbox.logo", .games, "107C10"),
        A("PlayStation", "playstation://", "playstation.logo", .games, "003791"),
        A("Duolingo", "duolingo://", "bird.fill", .games, "58CC02", pop: true),

        // Health
        A("Strava", "strava://", "figure.outdoor.cycle", .health, "FC4C02"),
        A("MyFitnessPal", "mfp://", "fork.knife.circle", .health, "0066EE"),
        A("Nike Run Club", "nikerunclub://", "figure.run.circle.fill", .health, "000000"),
        A("Calm", "calm://", "moon.stars.fill", .health, "4A90E2"),
        A("Headspace", "headspace://", "circle.fill", .health, "FF7E1D"),
        A("Peloton", "peloton://", "bicycle", .health, "000000"),
        A("Oura", "oura://", "circle.dotted", .health, "000000"),
        A("Flo", "flo://", "drop.circle.fill", .health, "FF6F91"),

        // Creative
        A("CapCut", "capcut://", "scissors", .creative, "000000", pop: true),
        A("VSCO", "vsco://", "circle.dashed", .creative, "000000"),
        A("Lightroom", "lightroom://", "camera.aperture", .creative, "31A8FF"),
        A("Snapseed", "snapseed://", "slider.horizontal.3", .creative, "34A853"),
        A("Picsart", "picsart://", "wand.and.stars", .creative, "FF3C8E"),
        A("Procreate", "procreate://", "pencil.tip", .creative, "000000"),
        A("Unfold", "unfold://", "square.stack.fill", .creative, "000000"),
        A("Facetune", "facetune://", "face.smiling.inverse", .creative, "7B61FF"),
        A("InShot", "inshot://", "film.fill", .creative, "FF3B5C"),

        // Tools
        A("Speedtest", "speedtest://", "speedometer", .tools, "141526"),
        A("Ring", "ring://", "bell.circle.fill", .tools, "1C9AD6"),
        A("Alexa", "alexa://", "circle.circle", .tools, "00CAFF"),
        A("Life360", "life360://", "location.fill", .tools, "8150E6"),
        A("Zillow", "zillow://", "house.circle.fill", .tools, "006AFF"),
        A("Authenticator", "otpauth://", "lock.rotation", .tools, "1A73E8"),
        A("Remote Desktop", "rdp://", "desktopcomputer", .tools, "0078D4"),

        // News
        A("New York Times", "nytimes://", "newspaper", .news, "000000"),
        A("CNN", "cnn://", "c.square.fill", .news, "CC0000"),
        A("Medium", "medium://", "m.square", .news, "000000"),
        A("Flipboard", "flipboard://", "f.square.fill", .news, "E12828"),
        A("Substack", "substack://", "envelope.circle.fill", .news, "FF6719"),

        // School
        A("Quizlet", "quizlet://", "rectangle.stack.fill", .school, "4255FF"),
        A("Khan Academy", "khanacademy://", "graduationcap.fill", .school, "14BF96"),
        A("Google Classroom", "googleclassroom://", "person.crop.rectangle.stack.fill", .school, "1E8E3E"),
        A("Canvas Student", "canvas-courses://", "studentdesk", .school, "E72429"),
        A("Photomath", "photomath://", "function", .school, "FF3E33"),
        A("Remind", "remind://", "bell.badge.fill", .school, "2B6CB0"),

        // Sports
        A("ESPN", "sportscenter://", "sportscourt.fill", .sports, "D00000"),
        A("theScore", "thescore://", "list.number", .sports, "000000"),
        A("NBA", "nba://", "basketball.fill", .sports, "1D428A"),
        A("NFL", "nfl://", "football.fill", .sports, "013369"),
        A("MLB", "mlbatbat://", "baseball.fill", .sports, "041E42"),
        A("FotMob", "fotmob://", "soccerball", .sports, "00985F"),
        // More apps (v0.2)
        A("Quora", "quora://", "questionmark.bubble.fill", .social, "B92B27"),
        A("Mastodon", "mastodon://", "bubble.left.and.text.bubble.right.fill", .social, "6364FF"),
        A("Nextdoor", "nextdoor://", "house.and.flag.fill", .social, "8ED500"),
        A("Patreon", "patreon://", "heart.circle.fill", .social, "FF424D"),
        A("Letterboxd", "letterboxd://", "film.stack.fill", .social, "202830"),
        A("Locket", "locket://", "heart.square.fill", .social, "F5B800"),
        A("Imgur", "imgur://", "photo.stack.fill", .social, "1BB76E"),
        A("Weibo", "sinaweibo://", "eye.fill", .social, "E6162D"),
        A("VK", "vk://", "person.2.fill", .social, "0077FF"),
        A("Grindr", "grindr://", "mappin.and.ellipse", .social, "F8C200"),
        A("KakaoTalk", "kakaotalk://", "bubble.left.fill", .chat, "FEE500"),
        A("Google Chat", "googlechat://", "bubble.left.and.bubble.right.fill", .google, "00AC47"),
        A("Google Voice", "googlevoice://", "phone.bubble.fill", .google, "1A73E8"),
        A("Google Earth", "comgoogleearth://", "globe.americas.fill", .google, "4285F4"),
        A("Webex", "wbx://", "video.circle.fill", .work, "00BCEB"),
        A("Element", "element://", "number.square.fill", .chat, "0DBD8B"),
        A("Fubo", "fubotv://", "sportscourt.fill", .video, "FA4616"),
        A("VLC", "vlc://", "play.circle.fill", .video, "FF8800"),
        A("Infuse", "infuse://", "play.rectangle.on.rectangle.fill", .video, "F25C05"),
        A("iHeartRadio", "iheartradio://", "dot.radiowaves.left.and.right", .music, "C6002B"),
        A("TuneIn", "tunein://", "radio.fill", .music, "14D8CC"),
        A("Audiomack", "audiomack://", "waveform", .music, "FFA200"),
        A("Castro", "castro://", "mic.fill", .music, "00B265"),
        A("Kindle", "kindle://", "book.fill", .news, "FF9900"),
        A("Goodreads", "goodreads://", "books.vertical.fill", .news, "553B08"),
        A("Wattpad", "wattpad://", "text.book.closed.fill", .news, "FF500A"),
        A("AliExpress", "aliexpress://", "cart.fill", .shopping, "E62E04"),
        A("Wish", "wish://", "star.fill", .shopping, "2FB7EC"),
        A("Vinted", "vinted://", "tshirt.fill", .shopping, "09B1BA"),
        A("GOAT", "goat://", "shoeprints.fill", .shopping, "000000"),
        A("Klarna", "klarna://", "creditcard.fill", .money, "FFB3C7"),
        A("Ticketmaster", "ticketmaster://", "ticket.fill", .shopping, "026CDF"),
        A("SeatGeek", "seatgeek://", "ticket.fill", .shopping, "FF5B49"),
        A("Groupon", "groupon://", "tag.fill", .shopping, "53A318"),
        A("Apple Store", "applestore://", "applelogo", .apple, "0071E3"),
        A("iTunes Store", "itms://", "star.circle.fill", .apple, "FB5BC5"),
        A("Watch", "bridge://", "applewatch", .apple, "1C1C1E"),
        A("Marketplace", "fb://marketplace", "storefront.fill", .shopping, "1877F2"),
        A("OpenTable", "opentable://", "fork.knife", .food, "DA3743"),
        A("Kayak", "kayak://", "airplane", .travel, "FF690F"),
        A("Skyscanner", "skyscanner://", "airplane.departure", .travel, "0062E3"),
        A("Tripadvisor", "tripadvisor://", "binoculars.fill", .travel, "34E0A1"),
        A("Flighty", "flighty://", "airplane.circle.fill", .travel, "1A1A1A"),
        A("FlightAware", "flightaware://", "location.north.line.fill", .travel, "002F5D"),
        A("GasBuddy", "gasbuddy://", "fuelpump.fill", .travel, "00A94F"),
        A("Moovit", "moovit://", "bus.fill", .travel, "F66B1E"),
        A("Lime", "lime://", "scooter", .travel, "00DE00"),
        A("Tesla", "tesla://", "car.fill", .travel, "CC0000"),
        A("Binance", "bnc://", "bitcoinsign.circle.fill", .money, "F0B90B"),
        A("YNAB", "ynab://", "dollarsign.circle.fill", .money, "3B5EDA"),
        A("Asana", "asana://", "circle.hexagonpath.fill", .work, "F06A6A"),
        A("ClickUp", "clickup://", "checkmark.square.fill", .work, "7B68EE"),
        A("Linear", "linear://", "line.3.horizontal.decrease.circle.fill", .work, "5E6AD2"),
        A("Fantastical", "x-fantastical3://", "calendar.circle.fill", .work, "E2403F"),
        A("Drafts", "drafts://", "square.and.pencil", .work, "4A90E2"),
        A("Bear", "bear://", "pawprint.fill", .work, "DD4C4F"),
        A("Craft", "craftdocs://", "doc.richtext.fill", .work, "2F80ED"),
        A("GoodNotes", "goodnotes://", "pencil.and.scribble", .school, "4D79FF"),
        A("Day One", "dayone://", "book.closed.fill", .work, "44C0FF"),
        A("OmniFocus", "omnifocus://", "checklist", .work, "8E44AD"),
        A("TickTick", "ticktick://", "checkmark.circle.fill", .work, "4772FA"),
        A("Termius", "termius://", "terminal.fill", .tools, "1F2A35"),
        A("Working Copy", "working-copy://", "chevron.left.forwardslash.chevron.right", .tools, "3B82F6"),
        A("Scriptable", "scriptable://", "curlybraces", .tools, "2E3440"),
        A("Spark Mail", "readdle-spark://", "paperplane.fill", .work, "1A6DFF"),
        A("Yahoo Mail", "ymail://", "envelope.fill", .work, "6001D2"),
        A("Proton Mail", "protonmail://", "lock.square.fill", .work, "6D4AFF"),
        A("Fitbit", "fitbit://", "figure.walk", .health, "00B0B9"),
        A("AllTrails", "alltrails://", "mountain.2.fill", .health, "428813"),
        A("MyChart", "epicmychart://", "cross.case.fill", .health, "C8102E"),
        A("Halide", "halide://", "camera.aperture", .creative, "F7C948"),
        A("Darkroom", "darkroom://", "camera.filters", .creative, "1C1C1E"),
        A("Anki", "anki://", "rectangle.on.rectangle.angled.fill", .school, "235390"),
        A("OneFootball", "onefootball://", "soccerball.inverse", .sports, "1A1A1A"),
        A("Wi-Fi", "App-prefs:WIFI", "wifi", .tools, "007AFF"),
        A("Bluetooth", "App-prefs:Bluetooth", "dot.radiowaves.right", .tools, "007AFF"),
        A("Battery", "App-prefs:BATTERY_USAGE", "battery.100percent.bolt", .tools, "34C759"),
        A("Wallpaper Settings", "App-prefs:Wallpaper", "photo.on.rectangle", .tools, "5AC8FA"),
        A("Display", "App-prefs:DISPLAY", "sun.max.fill", .tools, "007AFF"),
        // More games
        A("Subway Surfers", "subwaysurfers://", "figure.run", .games, "F7A21B"),
        A("Candy Crush", "candycrushsaga://", "circle.grid.3x3.fill", .games, "E8457C"),
        A("Among Us", "amongus://", "person.fill", .games, "C51111"),
        A("Geometry Dash", "geometrydash://", "square.fill", .games, "2ECC71"),
        A("8 Ball Pool", "eightballpool://", "circle.fill", .games, "1B5E20"),
        A("Call of Duty", "codm://", "scope", .games, "1A1A1A"),
        A("PUBG Mobile", "pubgmobile://", "scope", .games, "F2A900"),
        A("Free Fire", "freefire://", "flame.fill", .games, "FF6A00"),
        A("Genshin Impact", "yuanshengame://", "sparkles", .games, "5B8DEF"),
        A("Honkai Star Rail", "starrail://", "star.fill", .games, "2B2D5C"),
        A("Marvel Snap", "marvelsnap://", "rectangle.stack.fill", .games, "6A3FD8"),
        A("Monopoly GO", "monopolygo://", "dice.fill", .games, "D62828"),
        A("Royal Match", "royalmatch://", "crown.fill", .games, "3A6FE0"),
        A("Stumble Guys", "stumbleguys://", "figure.fall", .games, "FFB703"),
        A("Hay Day", "hayday://", "leaf.fill", .games, "7CB342"),
        A("Squad Busters", "squadbusters://", "person.3.fill", .games, "FF7A00"),
        A("Block Blast", "blockblast://", "square.grid.3x3.fill", .games, "3D5AFE"),
        A("NYT Games", "nytgames://", "puzzlepiece.fill", .games, "121212"),
        A("Pokémon TCG Pocket", "pokemontcgp://", "rectangle.portrait.on.rectangle.portrait.fill", .games, "FFCB05"),
        A("EA FC Mobile", "fcmobile://", "soccerball", .games, "0D1B2A"),
        A("NBA 2K", "nba2k://", "basketball.fill", .games, "E03A3E"),
        A("Asphalt", "asphalt://", "flag.checkered", .games, "E5004F"),
        A("Rocket League", "rocketleague://", "car.fill", .games, "0A84FF"),

        // AI
        A("Character.AI", "characterai://", "bubble.left.and.bubble.right.fill", .work, "18181B"),
        A("Copilot", "ms-copilot://", "sparkles", .work, "1F6FEB"),
        A("Grok", "grok://", "bolt.horizontal.fill", .work, "000000"),
        A("Meta AI", "metaai://", "circle.dotted", .work, "0467DF"),
        A("Google Lens", "google://lens", "camera.viewfinder", .google, "4285F4"),

        // Food
        A("Wendy's", "wendys://", "takeoutbag.and.cup.and.straw.fill", .food, "E2203D"),
        A("Burger King", "burgerking://", "takeoutbag.and.cup.and.straw.fill", .food, "F5821F"),
        A("Subway", "subway://", "fork.knife", .food, "008C15"),
        A("Popeyes", "popeyes://", "fork.knife", .food, "F25822"),
        A("KFC", "kfc://", "fork.knife", .food, "E4002B"),
        A("Wingstop", "wingstop://", "flame.fill", .food, "006938"),
        A("Panera", "panera://", "cup.and.saucer.fill", .food, "52722E"),
        A("Dutch Bros", "dutchbros://", "cup.and.saucer.fill", .food, "1E3C72"),
        A("Pizza Hut", "pizzahut://", "fork.knife", .food, "EE3124"),
        A("Papa Johns", "papajohns://", "fork.knife", .food, "006341"),
        A("Panda Express", "pandaexpress://", "fork.knife", .food, "D0021B"),
        A("Raising Cane's", "raisingcanes://", "fork.knife", .food, "C8102E"),
        A("Sonic", "sonicdrivein://", "car.fill", .food, "0055A5"),

        // Shopping
        A("Walgreens", "walgreens://", "pills.fill", .shopping, "E31837"),
        A("CVS", "cvs://", "pills.fill", .shopping, "CC0000"),
        A("Kroger", "kroger://", "cart.fill", .shopping, "0F4BA0"),
        A("Lowe's", "lowes://", "hammer.fill", .shopping, "004990"),
        A("Ulta", "ulta://", "sparkles", .shopping, "F15A22"),
        A("H&M", "hm://", "tshirt.fill", .shopping, "E50010"),
        A("Zara", "zara://", "tshirt.fill", .shopping, "000000"),
        A("Adidas", "adidas://", "figure.run", .shopping, "000000"),
        A("Lululemon", "lululemon://", "figure.yoga", .shopping, "D22030"),
        A("Macy's", "macys://", "star.fill", .shopping, "E21A2C"),
        A("Nordstrom", "nordstrom://", "bag.fill", .shopping, "000000"),
        A("Hollister", "hollister://", "sun.horizon.fill", .shopping, "8B2332"),

        // Money
        A("SoFi", "sofi://", "building.columns.fill", .money, "00A2C7"),
        A("Chime", "chime://", "dollarsign.circle.fill", .money, "1EC677"),
        A("Fidelity", "fidelity://", "chart.line.uptrend.xyaxis", .money, "368727"),
        A("Schwab", "schwab://", "chart.line.uptrend.xyaxis", .money, "00A0DF"),
        A("Webull", "webull://", "chart.bar.fill", .money, "0B5BFF"),

        // Video and music
        A("YouTube Kids", "youtubekids://", "play.rectangle.fill", .video, "FF0000"),
        A("YouTube TV", "youtubetv://", "play.tv.fill", .video, "FF0000"),
        A("Sling TV", "sling://", "tv.fill", .video, "0F7CFF"),
        A("Genius", "genius://", "music.mic", .music, "FFFF64"),
        A("Bandcamp", "bandcamp://", "music.note", .music, "1DA0C3"),

        // School
        A("Kahoot!", "kahoot://", "questionmark.circle.fill", .school, "46178F"),
        A("Brainly", "brainly://", "brain.head.profile", .school, "163BF3"),
        A("Schoology", "schoology://", "graduationcap.fill", .school, "0677BA"),
        A("PowerSchool", "powerschool://", "graduationcap.fill", .school, "00427C"),
        A("Gauth", "gauth://", "camera.viewfinder", .school, "3F6BFF"),

        // Sports and travel
        A("Sleeper", "sleeper://", "trophy.fill", .sports, "18202F"),
        A("Yahoo Sports", "ysports://", "sportscourt.fill", .sports, "6001D2"),
        A("F1 TV", "f1tv://", "flag.checkered", .sports, "E10600"),
        A("Marriott Bonvoy", "marriott://", "bed.double.fill", .travel, "1C1C1C"),
        A("Hilton Honors", "hhonors://", "bed.double.fill", .travel, "104C97"),
        A("Amtrak", "amtrak://", "tram.fill", .travel, "1A5C8F"),
        A("Turo", "turo://", "car.fill", .travel, "121214"),
        A("JetBlue", "jetblue://", "airplane", .travel, "003876"),

        // Tools
        A("NordVPN", "nordvpn://", "lock.shield.fill", .tools, "4687FF"),
        A("Proton VPN", "protonvpn://", "lock.shield.fill", .tools, "6D4AFF"),
        A("Google One", "googleone://", "icloud.fill", .google, "4285F4"),
        A("Passwords", "App-prefs:PASSWORDS", "key.fill", .apple, "34C759"),
        A("Journal", "journal://", "book.closed.fill", .apple, "B86FD8"),
        A("Magnifier", "magnifier://", "plus.magnifyingglass", .apple, "1C1C1E"),
        A("Compass", "compass://", "location.north.circle.fill", .apple, "1C1C1E"),
    ]

    static func filtered(_ list: [CatalogApp], category: AppCategory?, search: String) -> [CatalogApp] {
        var out = list
        if let category {
            if category == .popular { out = out.filter { $0.popular } }
            else { out = out.filter { $0.category == category } }
        }
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty { out = out.filter { $0.name.lowercased().contains(q) } }
        return out
    }
}
