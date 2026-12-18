import Foundation

/// Short public-domain quotes for the quote widget. Never theme text.
struct Quote { let text: String; let by: String }

enum Quotes {
    static let all: [Quote] = [
        .init(text: "Be not afraid of greatness.", by: "William Shakespeare"),
        .init(text: "We are such stuff as dreams are made on.", by: "William Shakespeare"),
        .init(text: "All that glisters is not gold.", by: "William Shakespeare"),
        .init(text: "Hope is the thing with feathers.", by: "Emily Dickinson"),
        .init(text: "I dwell in Possibility.", by: "Emily Dickinson"),
        .init(text: "Hitch your wagon to a star.", by: "Ralph Waldo Emerson"),
        .init(text: "Heaven is under our feet as well as over our heads.", by: "Henry David Thoreau"),
        .init(text: "Energy is eternal delight.", by: "William Blake"),
        .init(text: "To see a World in a Grain of Sand.", by: "William Blake"),
        .init(text: "Tread softly because you tread on my dreams.", by: "W. B. Yeats"),
        .init(text: "Well done is better than well said.", by: "Benjamin Franklin"),
        .init(text: "Dwell on the beauty of life.", by: "Marcus Aurelius"),
        .init(text: "Act as if what you do makes a difference. It does.", by: "William James"),
        .init(text: "Fortune favors the bold.", by: "Virgil"),
        .init(text: "Through hardship to the stars.", by: "Latin motto"),
        .init(text: "Seize the day.", by: "Horace"),
        .init(text: "Knowledge is power.", by: "Francis Bacon"),
        .init(text: "Fall seven times, stand up eight.", by: "Japanese proverb"),
        .init(text: "Little by little, one travels far.", by: "Spanish proverb"),
        .init(text: "The best way out is always through.", by: "Robert Frost"),
    ]

    static let picks: [String: Quote] = [
        "candyCane": .init(text: "'Tis the season to be jolly.", by: "Deck the Halls"),
        "silentNight": .init(text: "All is calm, all is bright.", by: "Silent Night"),
        "northPole": .init(text: "Joy to the world.", by: "Isaac Watts"),
        "heroSplash": .init(text: "Be not afraid of greatness.", by: "William Shakespeare"),
        "brainrot": .init(text: "I came, I saw, I conquered.", by: "Julius Caesar"),
        "volcano": .init(text: "Energy is eternal delight.", by: "William Blake"),
        "goldRush": .init(text: "All that glisters is not gold.", by: "William Shakespeare"),
        "milkyWay": .init(text: "Through hardship to the stars.", by: "Latin motto"),
        "deepSpace": .init(text: "Hitch your wagon to a star.", by: "Ralph Waldo Emerson"),
        "auraFarm": .init(text: "Fortune favors the bold.", by: "Virgil"),
        "countdown": .init(text: "Ring out the old, ring in the new.", by: "Alfred Tennyson"),
        "twinkle": .init(text: "Twinkle, twinkle, little star.", by: "Jane Taylor"),
        "gingerbread": .init(text: "Run, run, as fast as you can!", by: "The Gingerbread Man"),
        "evergreen": .init(text: "O Christmas tree, how lovely are your branches.", by: "O Tannenbaum"),
        "frostbite": .init(text: "Blow, blow, thou winter wind.", by: "William Shakespeare"),
        "alpine": .init(text: "Great things are done when men and mountains meet.", by: "William Blake"),
        "rainyDay": .init(text: "Into each life some rain must fall.", by: "H. W. Longfellow"),
        "thunder": .init(text: "Blow, winds, and crack your cheeks!", by: "William Shakespeare"),
        "oceanDeep": .init(text: "Roll on, thou deep and dark blue Ocean, roll!", by: "Lord Byron"),
        "campfire": .init(text: "A little spark is followed by great flame.", by: "Dante Alighieri"),
        "cherryBlossom": .init(text: "The earth laughs in flowers.", by: "Ralph Waldo Emerson"),
        "forest": .init(text: "The clearest way into the Universe is through a forest wilderness.", by: "John Muir"),
        "rainforest": .init(text: "In every walk with nature one receives far more than he seeks.", by: "John Muir"),
        "maple": .init(text: "Every leaf speaks bliss to me.", by: "Emily Brontë"),
        "harvest": .init(text: "Delicious autumn! My very soul is wedded to it.", by: "George Eliot"),
        "haunt": .init(text: "Something wicked this way comes.", by: "William Shakespeare"),
        "pumpkinNight": .init(text: "Double, double toil and trouble.", by: "William Shakespeare"),
        "loveLetter": .init(text: "Love looks not with the eyes, but with the mind.", by: "William Shakespeare"),
        "crush": .init(text: "The course of true love never did run smooth.", by: "William Shakespeare"),
        "villainHour": .init(text: "Better to reign in Hell, than serve in Heaven.", by: "John Milton"),
        "blockBuilder": .init(text: "Rome was not built in a day.", by: "Proverb"),
        "sketchbook": .init(text: "Every artist was first an amateur.", by: "Ralph Waldo Emerson"),
        "carbon": .init(text: "Less is more.", by: "Robert Browning"),
        "sunsetDrive": .init(text: "Afoot and light-hearted I take to the open road.", by: "Walt Whitman"),
    ]

    static func pick(for id: String, n: Int = 0) -> Quote {
        if n == 0, let q = picks[id] { return q }
        let h = id.unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) &+ $1.value }
        return all[Int((h &+ UInt32(n)) % UInt32(all.count))]
    }
}
