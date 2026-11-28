import Foundation

/// Ocena po odkryciu fiszki.
enum Rating: Int, CaseIterable, Identifiable, Hashable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4

    var id: Int { rawValue }

    /// Stały klucz (np. do identyfikatorów dostępności).
    var key: String {
        switch self {
        case .again: return "again"
        case .hard: return "hard"
        case .good: return "good"
        case .easy: return "easy"
        }
    }

    var title: String {
        switch self {
        case .again: return "Znowu"
        case .hard: return "Trudne"
        case .good: return "Dobrze"
        case .easy: return "Łatwe"
        }
    }
}

/// Czysty stan algorytmu powtórek jednej fiszki.
struct SRSState: Equatable {
    var phase: CardPhase = .new
    var ease: Double = 2.5
    var intervalDays: Double = 0
    var stepIndex: Int = 0
    var due: Date
    var reps: Int = 0
    var lapses: Int = 0
}

struct SchedulerConfig: Equatable {
    /// Kroki nauki nowej fiszki (sekundy).
    var learningSteps: [TimeInterval] = [60, 600]
    /// Kroki ponownej nauki po pomyłce (sekundy).
    var relearningSteps: [TimeInterval] = [600]
    var graduatingIntervalDays: Double = 1
    var easyIntervalDays: Double = 4
    var startingEase: Double = 2.5
    var minimumEase: Double = 1.3
    var easyBonus: Double = 1.3
    var hardMultiplier: Double = 1.2
    var lapseMultiplier: Double = 0.5
    var maximumIntervalDays: Double = 36_500
}

/// Algorytm w stylu Anki (SM-2): na podstawie oceny wylicza, kiedy fiszka ma wrócić.
struct Scheduler {
    var config = SchedulerConfig()
    var calendar = Calendar.current

    func schedule(_ state: SRSState, rating: Rating, now: Date) -> SRSState {
        var s = state
        s.reps += 1

        switch state.phase {
        case .new, .learning:
            let steps = nonEmpty(config.learningSteps)
            let index = min(max(0, state.phase == .new ? 0 : state.stepIndex), steps.count - 1)
            switch rating {
            case .again:
                s.phase = .learning
                s.stepIndex = 0
                s.due = now.addingTimeInterval(steps[0])
            case .hard:
                s.phase = .learning
                s.stepIndex = index
                s.due = now.addingTimeInterval(hardDelay(steps: steps, index: index))
            case .good:
                let next = index + 1
                if next < steps.count {
                    s.phase = .learning
                    s.stepIndex = next
                    s.due = now.addingTimeInterval(steps[next])
                } else {
                    s.ease = state.phase == .new ? config.startingEase : state.ease
                    setReview(&s, days: config.graduatingIntervalDays, now: now)
                }
            case .easy:
                s.ease = state.phase == .new ? config.startingEase : state.ease
                setReview(&s, days: config.easyIntervalDays, now: now)
            }

        case .review:
            let current = max(1, state.intervalDays)
            let hard = hardInterval(current)
            let good = goodInterval(current, ease: state.ease, hard: hard)
            switch rating {
            case .again:
                s.lapses += 1
                s.ease = max(config.minimumEase, state.ease - 0.2)
                s.intervalDays = clamp(max(1, (current * config.lapseMultiplier).rounded()))
                s.phase = .relearning
                s.stepIndex = 0
                s.due = now.addingTimeInterval(nonEmpty(config.relearningSteps)[0])
            case .hard:
                s.ease = max(config.minimumEase, state.ease - 0.15)
                setReview(&s, days: hard, now: now)
            case .good:
                setReview(&s, days: good, now: now)
            case .easy:
                s.ease = state.ease + 0.15
                setReview(&s, days: easyInterval(current, ease: state.ease, good: good), now: now)
            }

        case .relearning:
            let steps = nonEmpty(config.relearningSteps)
            let index = min(max(0, state.stepIndex), steps.count - 1)
            switch rating {
            case .again:
                s.stepIndex = 0
                s.due = now.addingTimeInterval(steps[0])
            case .hard:
                s.stepIndex = index
                s.due = now.addingTimeInterval(hardDelay(steps: steps, index: index))
            case .good:
                let next = index + 1
                if next < steps.count {
                    s.stepIndex = next
                    s.due = now.addingTimeInterval(steps[next])
                } else {
                    setReview(&s, days: max(1, state.intervalDays), now: now)
                }
            case .easy:
                setReview(&s, days: max(1, state.intervalDays) + 1, now: now)
            }
        }
        return s
    }

    /// Stan po każdej z czterech ocen — do podpisów pod przyciskami.
    func preview(_ state: SRSState, now: Date) -> [Rating: SRSState] {
        var result: [Rating: SRSState] = [:]
        for rating in Rating.allCases {
            result[rating] = schedule(state, rating: rating, now: now)
        }
        return result
    }

    /// Podpisy interwałów, np. „1 min", „6 min", „1 d", „4 d".
    func intervalLabels(_ state: SRSState, now: Date) -> [Rating: String] {
        preview(state, now: now).mapValues { Self.label(for: $0, now: now) }
    }

    static func label(for state: SRSState, now: Date) -> String {
        if state.phase == .review {
            return IntervalFormatter.short(days: state.intervalDays)
        }
        return IntervalFormatter.short(seconds: state.due.timeIntervalSince(now))
    }

    // MARK: - Pomocnicze

    private func nonEmpty(_ steps: [TimeInterval]) -> [TimeInterval] {
        steps.isEmpty ? [60] : steps
    }

    private func hardDelay(steps: [TimeInterval], index: Int) -> TimeInterval {
        if index == 0 {
            if steps.count > 1 { return (steps[0] + steps[1]) / 2 }
            return min(steps[0] * 1.5, steps[0] + 86_400)
        }
        return steps[index]
    }

    private func hardInterval(_ current: Double) -> Double {
        clamp(max(current + 1, (current * config.hardMultiplier).rounded()))
    }

    private func goodInterval(_ current: Double, ease: Double, hard: Double) -> Double {
        clamp(max(hard + 1, (current * ease).rounded()))
    }

    private func easyInterval(_ current: Double, ease: Double, good: Double) -> Double {
        clamp(max(good + 1, (current * ease * config.easyBonus).rounded()))
    }

    private func clamp(_ days: Double) -> Double {
        min(config.maximumIntervalDays, max(1, days))
    }

    private func setReview(_ s: inout SRSState, days: Double, now: Date) {
        let d = clamp(days.rounded())
        s.phase = .review
        s.stepIndex = 0
        s.intervalDays = d
        let startOfDay = calendar.startOfDay(for: now)
        s.due = calendar.date(byAdding: .day, value: Int(d), to: startOfDay)
            ?? now.addingTimeInterval(d * 86_400)
    }
}
