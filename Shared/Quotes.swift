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
    ]

    static func pick(for id: String, n: Int = 0) -> Quote {
        if n == 0, let q = picks[id] { return q }
        let h = id.unicodeScalars.reduce(UInt32(5381)) { ($0 &* 33) &+ $1.value }
        return all[Int((h &+ UInt32(n)) % UInt32(all.count))]
    }
}
