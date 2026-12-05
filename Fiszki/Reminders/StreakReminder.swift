import Foundation
import SwiftData
import UserNotifications

/// Ustawienia przypomnienia o streaku (zapisane w UserDefaults, używane przez @AppStorage).
enum ReminderSettings {
    static let enabledKey = "streakReminderEnabled"
    static let minutesKey = "streakReminderMinutes"

    /// Domyślnie 19:00 (minuty od północy).
    static let defaultMinutes = 19 * 60

    static var isEnabled: Bool {
        UserDefaults.standard.bool(forKey: enabledKey)
    }

    static var minutes: Int {
        UserDefaults.standard.object(forKey: minutesKey) as? Int ?? defaultMinutes
    }
}

/// Stan grupy potrzebny do zaplanowania przypomnień.
struct ReminderDeckInfo: Equatable {
    var name: String
    /// Streak widoczny teraz (0, gdy przerwany).
    var streak: Int
    var doneToday: Bool
    /// Ile fiszek jest teraz do zrobienia.
    var dueNow: Int
}

struct PlannedReminder: Equatable {
    var id: String
    var date: Date
    var title: String
    var body: String
}

/// Planuje przypomnienia: codziennie o wybranej godzinie, jeśli któraś grupa nie ma zaliczonego dnia.
enum StreakReminderPlanner {
    static let idPrefix = "streak-reminder-"
    /// Na tyle dni naprzód planujemy przypomnienia (odświeżane przy każdym otwarciu aplikacji).
    static let daysAhead = 14

    static func plan(
        decks: [ReminderDeckInfo],
        minutes: Int,
        now: Date,
        days: Int = daysAhead,
        calendar: Calendar = .current
    ) -> [PlannedReminder] {
        guard !decks.isEmpty, days > 0 else { return [] }
        let hour = min(max(minutes / 60, 0), 23)
        let minute = min(max(minutes % 60, 0), 59)
        let today = calendar.startOfDay(for: now)

        var result: [PlannedReminder] = []
        for offset in 0..<days {
            guard let day = calendar.date(byAdding: .day, value: offset, to: today),
                  let fire = calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day),
                  fire > now
            else { continue }

            let content: (title: String, body: String)
            if offset == 0 {
                let pending = decks.filter { !$0.doneToday }
                guard !pending.isEmpty else { continue }
                content = todayContent(pending)
            } else {
                content = laterContent(decks, daysFromNow: offset)
            }
            result.append(PlannedReminder(id: idPrefix + "\(offset)", date: fire, title: content.title, body: content.body))
        }
        return result
    }

    /// Dziś wiemy dokładnie, które grupy czekają i ile w nich zostało.
    static func todayContent(_ pending: [ReminderDeckInfo]) -> (title: String, body: String) {
        let atRisk = pending.filter { $0.streak > 0 }.sorted { $0.streak > $1.streak }
        let due = pending.reduce(0) { $0 + $1.dueNow }

        if let top = atRisk.first {
            var body = "„\(top.name)”: \(PL.days(top.streak)) z rzędu"
            if atRisk.count > 1 {
                let others = atRisk.count - 1
                body += " (i \(others) " + PL.plural(others, one: "inna grupa", few: "inne grupy", many: "innych grup") + ")"
            }
            body += due > 0
                ? ". Zostało \(PL.cards(due)) — nie przerwij serii."
                : ". Zalicz dzień, żeby nie przerwać serii."
            return ("🔥 Nie strać streaka", body)
        }

        let body = due > 0
            ? "Na dziś czeka \(PL.cards(due)). Zalicz dzień i zacznij streak."
            : "Zalicz dzień i zacznij streak 🔥"
        return ("Czas na fiszki", body)
    }

    /// Na kolejne dni nie wiemy, co będzie zaległe — streak trwa, jeśli każdy dzień zostanie zaliczony.
    static func laterContent(_ decks: [ReminderDeckInfo], daysFromNow: Int) -> (title: String, body: String) {
        // Grupy z żywym streakiem: zaliczone dziś albo do zaliczenia dziś (a potem codziennie).
        let alive = decks.filter { $0.streak > 0 }.sorted { $0.streak > $1.streak }
        if let top = alive.first {
            // Seria w dniu przypomnienia (przed jego zaliczeniem), jeśli żaden dzień nie zostanie pominięty.
            // Zaliczone dziś: `streak` liczy już dziś; niezaliczone: liczy do wczoraj, dziś dojdzie +1.
            let streakThen = top.streak + daysFromNow - (top.doneToday ? 1 : 0)
            return ("🔥 Nie strać streaka",
                    "„\(top.name)”: \(PL.days(max(streakThen, 1))) z rzędu. Przerób dzisiejsze fiszki, żeby nie przerwać serii.")
        }
        return ("Czas na fiszki", "Kilka minut powtórek dziennie i streak 🔥 rośnie.")
    }
}

/// Planuje lokalne powiadomienia w systemie.
@MainActor
enum StreakReminderScheduler {
    static func requestAuthorization() async -> Bool {
        let center = UNUserNotificationCenter.current()
        do {
            return try await center.requestAuthorization(options: [.alert, .sound, .badge])
        } catch {
            return false
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Usuwa zaplanowane przypomnienia i planuje je od nowa według aktualnego stanu grup.
    static func reschedule(context: ModelContext, now: Date = .now) async {
        let decks = (try? context.fetch(FetchDescriptor<Deck>())) ?? []
        let infos = decks
            .filter { !$0.cards.isEmpty }
            .map { deck in
                ReminderDeckInfo(
                    name: deck.name,
                    streak: deck.displayedStreak(now: now),
                    doneToday: deck.isStreakDoneToday(now: now),
                    dueNow: deck.counts(now: now).total
                )
            }
        await reschedule(infos, now: now)
    }

    static func reschedule(_ decks: [ReminderDeckInfo], now: Date = .now) async {
        let center = UNUserNotificationCenter.current()
        let ids = (0..<StreakReminderPlanner.daysAhead).map { StreakReminderPlanner.idPrefix + "\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)

        guard ReminderSettings.isEnabled, !LaunchOptions.isUITesting else { return }
        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional || status == .ephemeral else { return }

        let calendar = Calendar.current
        let plan = StreakReminderPlanner.plan(decks: decks, minutes: ReminderSettings.minutes, now: now, calendar: calendar)
        for reminder in plan {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: reminder.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger))
        }
    }
}
