import Foundation

/// Polska odmiana liczebników.
enum PL {
    static func plural(_ n: Int, one: String, few: String, many: String) -> String {
        let n = abs(n)
        if n == 1 { return one }
        let m10 = n % 10
        let m100 = n % 100
        if (2...4).contains(m10) && !(12...14).contains(m100) { return few }
        return many
    }

    static func days(_ n: Int) -> String {
        "\(n) " + (n == 1 ? "dzień" : "dni")
    }

    static func cards(_ n: Int) -> String {
        "\(n) " + plural(n, one: "fiszka", few: "fiszki", many: "fiszek")
    }
}

enum IntervalFormatter {
    static func short(seconds: TimeInterval) -> String {
        let s = max(0, seconds)
        if s < 60 { return "<1 min" }
        if s < 3_600 { return "\(Int((s / 60).rounded())) min" }
        if s < 86_400 { return "\(Int((s / 3_600).rounded())) h" }
        return short(days: s / 86_400)
    }

    static func short(days: Double) -> String {
        let d = max(0, days)
        if d < 30 { return "\(max(1, Int(d.rounded()))) d" }
        if d < 365 { return "\(oneDecimal(d / 30)) mies." }
        return "\(oneDecimal(d / 365)) r."
    }

    /// Kiedy wypada termin: „teraz", „za 25 min", „jutro", „za 4 d".
    static func until(_ date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if date <= now { return "teraz" }
        let days = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: now),
            to: calendar.startOfDay(for: date)
        ).day ?? 0
        switch days {
        case ...0: return "za " + short(seconds: date.timeIntervalSince(now))
        case 1: return "jutro"
        default: return "za " + short(days: Double(days))
        }
    }

    private static func oneDecimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }
}
