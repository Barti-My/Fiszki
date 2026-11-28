import Foundation
import SwiftData

/// Etap nauki fiszki (jak w Anki).
enum CardPhase: Int, Codable, CaseIterable {
    case new = 0
    case learning = 1
    case review = 2
    case relearning = 3

    var title: String {
        switch self {
        case .new: return "Nowa"
        case .learning: return "Nauka"
        case .review: return "Powtórka"
        case .relearning: return "Ponowna nauka"
        }
    }
}

@Model
final class Card {
    var front: String = ""
    var back: String = ""
    var createdAt: Date = Date()

    // Stan algorytmu powtórek
    var phaseRaw: Int = 0
    var ease: Double = 2.5
    var intervalDays: Double = 0
    var stepIndex: Int = 0
    var due: Date = Date()
    var reps: Int = 0
    var lapses: Int = 0
    var lastReviewed: Date?

    var deck: Deck?

    init(front: String, back: String, createdAt: Date = .now) {
        self.front = front
        self.back = back
        self.createdAt = createdAt
        self.due = createdAt
    }

    var phase: CardPhase {
        get { CardPhase(rawValue: phaseRaw) ?? .new }
        set { phaseRaw = newValue.rawValue }
    }

    /// Stan SRS jako czysta wartość — wejście i wyjście dla `Scheduler`.
    var srs: SRSState {
        get {
            SRSState(
                phase: phase,
                ease: ease,
                intervalDays: intervalDays,
                stepIndex: stepIndex,
                due: due,
                reps: reps,
                lapses: lapses
            )
        }
        set {
            phaseRaw = newValue.phase.rawValue
            ease = newValue.ease
            intervalDays = newValue.intervalDays
            stepIndex = newValue.stepIndex
            due = newValue.due
            reps = newValue.reps
            lapses = newValue.lapses
        }
    }

    func resetProgress(now: Date = .now) {
        srs = SRSState(due: now)
        lastReviewed = nil
    }
}
