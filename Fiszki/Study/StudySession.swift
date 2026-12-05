import Foundation
import Observation

/// Jedna sesja nauki w grupie: kolejka fiszek, odkrywanie, oceny, streak.
@Observable
final class StudySession {
    let deck: Deck
    let isExtra: Bool
    /// Sesja „Więcej nowych słów": kolejne nowe słowa ponad dzienny limit.
    let isMoreNew: Bool

    private(set) var current: Card?
    /// Czy bieżąca fiszka jest pokazana odwrotnie (pytanie = tył fiszki).
    private(set) var reversed = false
    var showAnswer = false
    /// Liczba odpowiedzi (fiszka „Znowu” liczy się kilka razy).
    private(set) var reviewed = 0
    /// Liczba różnych fiszek przerobionych w sesji.
    private(set) var cardsStudied = 0
    private var seenCards = Set<ObjectIdentifier>()
    private(set) var ratingCounts: [Rating: Int] = [:]
    private(set) var finished = false
    private(set) var streakBefore: Int
    private(set) var streakAfter: Int
    /// Czy po tej sesji dzień jest zaliczony do streaku.
    private(set) var dayCompleted = false
    /// Kolor karteczki bieżącej fiszki (indeks w `Theme.deckPalette`).
    private(set) var colorIndex = 0
    /// Ostatnio pokazana fiszka — żeby dwie kolejne różne fiszki nie miały tego samego koloru.
    private var shownCard: Card?

    private var queue: [Card] = []
    private var learning: [Card] = []
    /// Stan sprzed każdej oceny w tej sesji — do cofania po kolei.
    private var history: [Snapshot] = []
    private let scheduler: Scheduler
    private let calendar: Calendar
    private let direction: StudyDirection
    private let randomBool: () -> Bool

    init(
        deck: Deck,
        extra: Bool = false,
        moreNew: Bool = false,
        now: Date = .now,
        scheduler: Scheduler = Scheduler(),
        calendar: Calendar = .current,
        randomBool: @escaping () -> Bool = { Bool.random() },
        shuffle: ([Card]) -> [Card] = { $0.shuffled() }
    ) {
        self.deck = deck
        self.isExtra = extra && !moreNew
        self.isMoreNew = moreNew
        self.scheduler = scheduler
        self.calendar = calendar
        self.direction = deck.direction
        self.randomBool = randomBool
        let streak = deck.displayedStreak(now: now, calendar: calendar)
        self.streakBefore = streak
        self.streakAfter = streak

        if moreNew {
            // Kolejne nowe słowa z grupy — po kolei albo losowo, zależnie od ustawienia grupy.
            let pool = deck.shuffled ? shuffle(deck.newCardsSorted) : deck.newCardsSorted
            queue = Array(pool.prefix(StudyDefaults.moreNewSessionSize))
        } else if extra {
            // Ćwiczenie dodatkowe: fiszki z najbliższym terminem, potem nowe.
            let upcoming = deck.cards.filter { $0.phase != .new }.sorted { $0.due < $1.due }
            queue = Array((upcoming + deck.newCardsSorted).prefix(StudyDefaults.extraSessionSize))
            if deck.shuffled { queue = shuffle(queue) }
        } else {
            let ahead = now.addingTimeInterval(StudyDefaults.learnAhead)
            let due = deck.dueCards(now: now)
            let limit = deck.newRemainingToday(now: now, calendar: calendar)
            if deck.shuffled {
                // Nowe słowa losowane z całej grupy, przemieszane z powtórkami.
                let newOnes = Array(shuffle(deck.newCardsSorted).prefix(limit))
                queue = shuffle(due + newOnes)
            } else {
                queue = due + Array(deck.newCardsSorted.prefix(limit))
            }
            learning = deck.cards.filter {
                ($0.phase == .learning || $0.phase == .relearning) && $0.due > now && $0.due <= ahead
            }
        }
        advance(now: now)
    }

    /// Ile fiszek zostało (łącznie z bieżącą).
    var remaining: Int {
        queue.count + learning.count + (current == nil ? 0 : 1)
    }

    var progress: Double {
        let total = reviewed + remaining
        return total == 0 ? 1 : Double(reviewed) / Double(total)
    }

    /// Tekst pytania bieżącej fiszki (zależy od kierunku nauki).
    var question: String {
        guard let current else { return "" }
        return reversed ? current.back : current.front
    }

    /// Tekst odpowiedzi bieżącej fiszki.
    var answer: String {
        guard let current else { return "" }
        return reversed ? current.front : current.back
    }

    private func pickReversed() -> Bool {
        switch direction {
        case .forward: return false
        case .reverse: return true
        case .mixed: return randomBool()
        }
    }

    func intervalLabels(now: Date = .now) -> [Rating: String] {
        guard let current else { return [:] }
        return scheduler.intervalLabels(current.srs, now: now)
    }

    func reveal() {
        guard current != nil else { return }
        showAnswer = true
    }

    /// Czy jest ocena, którą można cofnąć.
    var canUndo: Bool { !history.isEmpty }

    /// Cofa ostatnią ocenę: fiszka wraca z odsłoniętą odpowiedzią i poprzednim stanem powtórek,
    /// a licznik nowych słów i streak grupy wracają do stanu sprzed oceny.
    func undo() {
        guard let s = history.popLast() else { return }
        s.card.srs = s.cardSRS
        s.card.lastReviewed = s.cardLastReviewed
        deck.newStudiedDay = s.newStudiedDay
        deck.newStudiedCount = s.newStudiedCount
        deck.streakState = s.deckStreak

        current = s.card
        shownCard = s.card
        colorIndex = s.colorIndex
        reversed = s.reversed
        showAnswer = true
        queue = s.queue
        learning = s.learning
        reviewed = s.reviewed
        cardsStudied = s.cardsStudied
        seenCards = s.seenCards
        ratingCounts = s.ratingCounts
        finished = s.finished
        streakAfter = s.streakAfter
        dayCompleted = s.dayCompleted
    }

    func rate(_ rating: Rating, now: Date = .now) {
        guard let card = current else { return }
        history.append(Snapshot(
            card: card,
            cardSRS: card.srs,
            cardLastReviewed: card.lastReviewed,
            newStudiedDay: deck.newStudiedDay,
            newStudiedCount: deck.newStudiedCount,
            deckStreak: deck.streakState,
            reversed: reversed,
            colorIndex: colorIndex,
            queue: queue,
            learning: learning,
            reviewed: reviewed,
            cardsStudied: cardsStudied,
            seenCards: seenCards,
            ratingCounts: ratingCounts,
            finished: finished,
            streakAfter: streakAfter,
            dayCompleted: dayCompleted
        ))
        let wasNew = card.phase == .new
        card.srs = scheduler.schedule(card.srs, rating: rating, now: now)
        card.lastReviewed = now
        if wasNew { deck.registerNewCardStudied(now: now, calendar: calendar) }

        reviewed += 1
        ratingCounts[rating, default: 0] += 1
        if seenCards.insert(ObjectIdentifier(card)).inserted {
            cardsStudied = seenCards.count
        }

        let inLearning = card.phase == .learning || card.phase == .relearning
        if inLearning && card.due <= now.addingTimeInterval(StudyDefaults.learnAhead) {
            learning.append(card)
        }
        current = nil
        showAnswer = false
        advance(now: now)
    }

    private func advance(now: Date) {
        learning.sort { $0.due < $1.due }
        if let first = learning.first, first.due <= now {
            current = learning.removeFirst()
        } else if !queue.isEmpty {
            current = queue.removeFirst()
        } else if !learning.isEmpty {
            current = learning.removeFirst()
        } else {
            current = nil
            finish(now: now)
        }
        if let card = current {
            reversed = pickReversed()
            pickColor(for: card)
        }
    }

    /// Każda fiszka ma swój stały kolor; gdy wypada taki sam jak poprzedniej (innej) fiszki,
    /// bierze następny z palety.
    private func pickColor(for card: Card) {
        let count = Theme.deckPaletteCount
        var index = Self.noteColor(for: card, paletteCount: count)
        if let previous = shownCard, previous !== card, index == colorIndex {
            index = (index + 1) % count
        }
        colorIndex = index
        shownCard = card
    }

    /// Stały kolor fiszki z jej treści (FNV-1a — w przeciwieństwie do `hashValue` nie zmienia się między uruchomieniami).
    static func noteColor(for card: Card, paletteCount: Int = Theme.deckPaletteCount) -> Int {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in (card.front + "\u{1F}" + card.back).utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return Int(hash % UInt64(max(paletteCount, 1)))
    }

    private func finish(now: Date) {
        guard !finished else { return }
        finished = true
        if reviewed > 0 {
            deck.completeDayIfFinished(now: now, calendar: calendar)
        }
        streakAfter = deck.displayedStreak(now: now, calendar: calendar)
        dayCompleted = deck.isStreakDoneToday(now: now, calendar: calendar)
    }
}

private extension StudySession {
    /// Wszystko, co zmienia jedna ocena — w sesji, w fiszce i w grupie.
    struct Snapshot {
        let card: Card
        let cardSRS: SRSState
        let cardLastReviewed: Date?
        let newStudiedDay: Date?
        let newStudiedCount: Int
        let deckStreak: StreakState
        let reversed: Bool
        let colorIndex: Int
        let queue: [Card]
        let learning: [Card]
        let reviewed: Int
        let cardsStudied: Int
        let seenCards: Set<ObjectIdentifier>
        let ratingCounts: [Rating: Int]
        let finished: Bool
        let streakAfter: Int
        let dayCompleted: Bool
    }
}
