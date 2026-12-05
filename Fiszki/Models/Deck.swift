import Foundation
import SwiftData

/// W którą stronę pokazywać fiszki podczas nauki.
enum StudyDirection: Int, Codable, CaseIterable, Identifiable {
    /// Pytanie = przód fiszki (np. angielski → polski).
    case forward = 0
    /// Pytanie = tył fiszki (np. polski → angielski).
    case reverse = 1
    /// Losowo, osobno dla każdej pokazanej fiszki.
    case mixed = 2

    var id: Self { self }

    var title: String {
        switch self {
        case .forward: return "Normalnie"
        case .reverse: return "Odwrotnie"
        case .mixed: return "Losowo"
        }
    }

    var key: String {
        switch self {
        case .forward: return "forward"
        case .reverse: return "reverse"
        case .mixed: return "mixed"
        }
    }
}

@Model
final class Deck {
    var name: String = ""
    var emoji: String = "📚"
    var colorIndex: Int = 0
    var createdAt: Date = Date()

    /// Ile nowych fiszek dziennie wchodzi do nauki.
    var newPerDay: Int = 20
    var newStudiedDay: Date?
    var newStudiedCount: Int = 0

    /// Bez dziennego limitu nowych fiszek (wtedy `newPerDay` jest pomijane).
    var newUnlimited: Bool = false

    /// Kierunek nauki — `StudyDirection.rawValue`.
    var directionRaw: Int = 0
    /// Fiszki w losowej kolejności (nowe losowane z całej grupy) zamiast po kolei.
    var shuffled: Bool = false

    // Streak — osobny dla każdej grupy
    var currentStreak: Int = 0
    var bestStreak: Int = 0
    var lastCompletedDay: Date?

    @Relationship(deleteRule: .cascade, inverse: \Card.deck)
    var cards: [Card] = []

    init(name: String, emoji: String = "📚", colorIndex: Int = 0, newPerDay: Int = 20, createdAt: Date = .now) {
        self.name = name
        self.emoji = emoji
        self.colorIndex = colorIndex
        self.newPerDay = newPerDay
        self.createdAt = createdAt
    }

    var direction: StudyDirection {
        get { StudyDirection(rawValue: directionRaw) ?? .forward }
        set { directionRaw = newValue.rawValue }
    }
}
