import Foundation
import SwiftData
import CoreTransferable
import UniformTypeIdentifiers

struct ImportSummary: Equatable {
    var decksCreated = 0
    var decksUpdated = 0
    var cardsAdded = 0
    var cardsSkipped = 0

    var message: String {
        var parts: [String] = []
        if decksCreated > 0 { parts.append("Nowe grupy: \(decksCreated).") }
        if decksUpdated > 0 { parts.append("Uzupełnione grupy: \(decksUpdated).") }
        parts.append("Dodano \(PL.cards(cardsAdded)).")
        if cardsSkipped > 0 { parts.append("Pominięto duplikaty: \(cardsSkipped).") }
        return parts.joined(separator: " ")
    }
}

enum DeckImporter {
    /// Tworzy grupy z plików. Jeśli grupa o tej nazwie już istnieje, dopisuje tylko nowe fiszki.
    @discardableResult
    static func importDecks(_ files: [DeckFile], into context: ModelContext, now: Date = .now) throws -> ImportSummary {
        var summary = ImportSummary()
        var existing = try context.fetch(FetchDescriptor<Deck>())

        for file in files {
            let deck: Deck
            if let found = existing.first(where: { $0.name.localizedCaseInsensitiveCompare(file.name) == .orderedSame }) {
                deck = found
                summary.decksUpdated += 1
            } else {
                deck = Deck(
                    name: file.name,
                    emoji: file.emoji ?? "📚",
                    colorIndex: existing.count % Theme.deckPaletteCount,
                    createdAt: now
                )
                context.insert(deck)
                existing.append(deck)
                summary.decksCreated += 1
            }

            var known = Set(deck.cards.map { DeckFileCodec.duplicateKey(front: $0.front, back: $0.back) })
            for (index, cardFile) in file.cards.enumerated() {
                let key = DeckFileCodec.duplicateKey(front: cardFile.front, back: cardFile.back)
                guard known.insert(key).inserted else {
                    summary.cardsSkipped += 1
                    continue
                }
                // Rosnące znaczniki czasu zachowują kolejność z pliku.
                let card = Card(front: cardFile.front, back: cardFile.back, createdAt: now.addingTimeInterval(Double(index) * 0.001))
                context.insert(card)
                deck.cards.append(card)
                summary.cardsAdded += 1
            }
        }
        try context.save()
        return summary
    }

    static func export(_ deck: Deck) -> DeckFile {
        let cards = deck.cards
            .sorted { $0.createdAt < $1.createdAt }
            .map { CardFile(front: $0.front, back: $0.back) }
        return DeckFile(name: deck.name, emoji: deck.emoji, cards: cards)
    }
}

/// Plik JSON grupy do udostępnienia (ShareLink).
struct DeckExport: Transferable, Sendable {
    let file: DeckFile

    var fileName: String {
        let invalid = CharacterSet(charactersIn: "/\\?%*|\"<>:")
        let cleaned = file.name.components(separatedBy: invalid).joined()
        return cleaned.isEmpty ? "fiszki" : cleaned
    }

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .json) { export in
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(export.fileName).json")
            try DeckFileCodec.encode([export.file]).write(to: url, options: .atomic)
            return SentTransferredFile(url)
        }
    }
}
