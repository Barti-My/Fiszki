import Foundation

struct StreakState: Equatable {
    var current: Int = 0
    var best: Int = 0
    var lastCompletedDay: Date?
}

/// Streak liczy dni z rzędu, w których przerobiono wszystkie zaległe fiszki grupy.
enum StreakLogic {
    /// Zapisuje ukończenie dnia. Ten sam dzień nic nie zmienia, dzień po dniu = +1, przerwa = od nowa.
    static func completing(_ state: StreakState, on date: Date, calendar: Calendar = .current) -> StreakState {
        let today = calendar.startOfDay(for: date)
        var s = state
        if let last = state.lastCompletedDay.map({ calendar.startOfDay(for: $0) }) {
            if last == today { return state }
            let yesterday = calendar.date(byAdding: .day, value: -1, to: today)
            s.current = (last == yesterday) ? state.current + 1 : 1
        } else {
            s.current = 1
        }
        s.best = max(state.best, s.current)
        s.lastCompletedDay = today
        return s
    }

    /// Streak widoczny teraz: jeśli wczoraj i dziś nic nie ukończono, streak jest przerwany (0).
    static func displayed(_ state: StreakState, now: Date, calendar: Calendar = .current) -> Int {
        guard let last = state.lastCompletedDay else { return 0 }
        let lastDay = calendar.startOfDay(for: last)
        let today = calendar.startOfDay(for: now)
        if lastDay == today { return state.current }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today), lastDay == yesterday {
            return state.current
        }
        return 0
    }

    static func isDone(_ state: StreakState, on now: Date, calendar: Calendar = .current) -> Bool {
        guard let last = state.lastCompletedDay else { return false }
        return calendar.isDate(last, inSameDayAs: now)
    }
}
