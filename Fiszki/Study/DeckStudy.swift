import Foundation

enum StudyDefaults {
    /// Fiszki w nauce, które wrócą w ciągu tego czasu, pokazujemy jeszcze w tej samej sesji.
    static let learnAhead: TimeInterval = 20 * 60
    /// Ile fiszek bierze sesja „Ćwicz dodatkowo".
    static let extraSessionSize = 10
    /// Ile nowych słów bierze sesja „Więcej nowych słów" (ponad dzienny limit).
    static let moreNewSessionSize = 10
}

struct DeckCounts: Equatable {
    var new = 0
    var learning = 0
    var review = 0
    var total: Int { new + learning + review }
}

extension Deck {
    // MARK: Streak

    var streakState: StreakState {
        get { StreakState(current: currentStreak, best: bestStreak, lastCompletedDay: lastCompletedDay) }
        set {
            currentStreak = newValue.current
            bestStreak = newValue.best
            lastCompletedDay = newValue.lastCompletedDay
        }
    }

    func displayedStreak(now: Date = .now, calendar: Calendar = .current) -> Int {
        StreakLogic.displayed(streakState, now: now, calendar: calendar)
    }

    func isStreakDoneToday(now: Date = .now, calendar: Calendar = .current) -> Bool {
        StreakLogic.isDone(streakState, on: now, calendar: calendar)
    }

    /// Zalicza dzień do streaku, jeśli w grupie nie zostało już nic do zrobienia.
    @discardableResult
    func completeDayIfFinished(now: Date = .now, calendar: Calendar = .current) -> Bool {
        guard !hasWorkToday(now: now, calendar: calendar) else { return false }
        let before = streakState
        let after = StreakLogic.completing(before, on: now, calendar: calendar)
        streakState = after
        return after != before
    }

    // MARK: Limity i liczniki

    func newRemainingToday(now: Date = .now, calendar: Calendar = .current) -> Int {
        if newUnlimited { return Int.max }
        if let day = newStudiedDay, calendar.isDate(day, inSameDayAs: now) {
            return max(0, newPerDay - newStudiedCount)
        }
        return max(0, newPerDay)
    }

    func registerNewCardStudied(now: Date = .now, calendar: Calendar = .current) {
        if let day = newStudiedDay, calendar.isDate(day, inSameDayAs: now) {
            newStudiedCount += 1
        } else {
            newStudiedDay = calendar.startOfDay(for: now)
            newStudiedCount = 1
        }
    }

    var newCardsSorted: [Card] {
        cards.filter { $0.phase == .new }.sorted { $0.createdAt < $1.createdAt }
    }

    /// Fiszki (nie nowe), których termin już minął.
    func dueCards(now: Date = .now) -> [Card] {
        cards.filter { $0.phase != .new && $0.due <= now }.sorted { $0.due < $1.due }
    }

    func counts(now: Date = .now, calendar: Calendar = .current) -> DeckCounts {
        var c = DeckCounts()
        var newTotal = 0
        for card in cards {
            switch card.phase {
            case .new:
                newTotal += 1
            case .learning, .relearning:
                if card.due <= now { c.learning += 1 }
            case .review:
                if card.due <= now { c.review += 1 }
            }
        }
        c.new = min(newTotal, newRemainingToday(now: now, calendar: calendar))
        return c
    }

    /// Czy w grupie jest dziś coś do zrobienia (zaległe powtórki, nauka w toku lub nowe w limicie).
    func hasWorkToday(now: Date = .now, calendar: Calendar = .current) -> Bool {
        let ahead = now.addingTimeInterval(StudyDefaults.learnAhead)
        var hasNew = false
        for card in cards {
            switch card.phase {
            case .new:
                hasNew = true
            case .learning, .relearning:
                if card.due <= ahead { return true }
            case .review:
                if card.due <= now { return true }
            }
        }
        return hasNew && newRemainingToday(now: now, calendar: calendar) > 0
    }
}
