import Foundation
import SwiftData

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
}
