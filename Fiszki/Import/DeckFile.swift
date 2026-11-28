import Foundation

/// Format pliku JSON z fiszkami:
/// `{ "name": "Angielski", "emoji": "🇬🇧", "cards": [ { "front": "dog", "back": "pies" } ] }`
/// albo tablica takich obiektów.
struct DeckFile: Codable, Equatable, Sendable {
    var name: String
    var emoji: String?
    var cards: [CardFile]

    init(name: String, emoji: String? = nil, cards: [CardFile]) {
        self.name = name
        self.emoji = emoji
        self.cards = cards
    }

    private enum CodingKeys: String, CodingKey {
        case name, emoji, cards
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        emoji = try c.decodeIfPresent(String.self, forKey: .emoji)
        cards = try c.decodeIfPresent([CardFile].self, forKey: .cards) ?? []
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encodeIfPresent(emoji, forKey: .emoji)
        try c.encode(cards, forKey: .cards)
    }
}

struct CardFile: Codable, Equatable, Sendable {
    var front: String
    var back: String

    init(front: String, back: String) {
        self.front = front
        self.back = back
    }

    private enum CodingKeys: String, CodingKey {
        case front, back
        // Akceptowane zamienniki
        case word, translation, question, answer
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let front = try Self.first(c, [.front, .word, .question])
        let back = try Self.first(c, [.back, .translation, .answer])
        guard let front, let back else {
            throw DecodingError.dataCorrupted(.init(
                codingPath: c.codingPath,
                debugDescription: "Każda fiszka musi mieć pola \"front\" i \"back\"."
            ))
        }
        self.front = front
        self.back = back
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(front, forKey: .front)
        try c.encode(back, forKey: .back)
    }

    private static func first(_ c: KeyedDecodingContainer<CodingKeys>, _ keys: [CodingKeys]) throws -> String? {
        for key in keys {
            if let value = try c.decodeIfPresent(String.self, forKey: key) { return value }
        }
        return nil
    }
}

enum DeckFileError: LocalizedError, Equatable {
    case invalidJSON(String)
    case noCards

    var errorDescription: String? {
        switch self {
        case .invalidJSON(let details): return "Nieprawidłowy plik JSON. \(details)"
        case .noCards: return "Plik nie zawiera żadnych fiszek."
        }
    }
}

enum DeckFileCodec {
    /// Dekoduje jedną grupę albo tablicę grup. Przycina spacje, pomija puste fiszki i duplikaty.
    static func decode(_ data: Data, fallbackName: String = "Nowa grupa") throws -> [DeckFile] {
        var bytes = data
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes = bytes.dropFirst(3) }

        let firstChar = bytes.first { !($0 == 0x20 || $0 == 0x0A || $0 == 0x0D || $0 == 0x09) }
        let decoder = JSONDecoder()
        var decks: [DeckFile]
        do {
            switch firstChar {
            case UInt8(ascii: "[")?:
                decks = try decoder.decode([DeckFile].self, from: Data(bytes))
            case UInt8(ascii: "{")?:
                decks = [try decoder.decode(DeckFile.self, from: Data(bytes))]
            default:
                throw DeckFileError.invalidJSON("Plik powinien zaczynać się od { albo [.")
            }
        } catch let error as DeckFileError {
            throw error
        } catch let error as DecodingError {
            throw DeckFileError.invalidJSON(describe(error))
        } catch {
            throw DeckFileError.invalidJSON(error.localizedDescription)
        }

        let isMany = decks.count > 1
        decks = decks.enumerated().map { index, deck in
            normalized(deck, fallbackName: isMany ? "\(fallbackName) \(index + 1)" : fallbackName)
        }
        guard decks.contains(where: { !$0.cards.isEmpty }) else { throw DeckFileError.noCards }
        return decks.filter { !$0.cards.isEmpty }
    }

    static func encode(_ decks: [DeckFile]) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .withoutEscapingSlashes]
        if decks.count == 1 {
            return try encoder.encode(decks[0])
        }
        return try encoder.encode(decks)
    }

    static func normalized(_ deck: DeckFile, fallbackName: String) -> DeckFile {
        let name = deck.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let emoji = deck.emoji?.trimmingCharacters(in: .whitespacesAndNewlines)
        var seen = Set<String>()
        var cards: [CardFile] = []
        for card in deck.cards {
            let front = card.front.trimmingCharacters(in: .whitespacesAndNewlines)
            let back = card.back.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !front.isEmpty, !back.isEmpty else { continue }
            let key = duplicateKey(front: front, back: back)
            guard seen.insert(key).inserted else { continue }
            cards.append(CardFile(front: front, back: back))
        }
        return DeckFile(
            name: name.isEmpty ? fallbackName : name,
            emoji: (emoji?.isEmpty ?? true) ? nil : emoji,
            cards: cards
        )
    }

    static func duplicateKey(front: String, back: String) -> String {
        front.lowercased() + "\u{1F}" + back.lowercased()
    }

    private static func describe(_ error: DecodingError) -> String {
        func path(_ ctx: DecodingError.Context) -> String {
            let p = ctx.codingPath.map { key in
                key.intValue.map { "[\($0)]" } ?? key.stringValue
            }.joined(separator: ".")
            return p.isEmpty ? "" : " (miejsce: \(p))"
        }
        switch error {
        case .dataCorrupted(let ctx):
            if ctx.codingPath.isEmpty { return "Sprawdź przecinki, cudzysłowy i nawiasy." }
            return ctx.debugDescription + path(ctx)
        case .keyNotFound(let key, let ctx):
            return "Brakuje pola \"\(key.stringValue)\"" + path(ctx) + "."
        case .typeMismatch(_, let ctx), .valueNotFound(_, let ctx):
            return "Nieprawidłowa wartość" + path(ctx) + "."
        @unknown default:
            return error.localizedDescription
        }
    }
}
