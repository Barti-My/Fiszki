import XCTest
@testable import Fiszki

final class StreakReminderTests: XCTestCase {
    private let cal = TestClock.calendar
    private let at19 = 19 * 60

    private func deck(_ name: String = "Angielski", streak: Int = 0, done: Bool = false, due: Int = 0) -> ReminderDeckInfo {
        ReminderDeckInfo(name: name, streak: streak, doneToday: done, dueNow: due)
    }

    func testNoDecksNoReminders() {
        XCTAssertEqual(StreakReminderPlanner.plan(decks: [], minutes: at19, now: TestClock.day(0), calendar: cal), [])
    }

    func testPlansTodayAndFollowingDaysAtChosenTime() {
        let plan = StreakReminderPlanner.plan(decks: [deck(due: 5)], minutes: at19, now: TestClock.day(0), days: 3, calendar: cal)
        XCTAssertEqual(plan.map(\.date), [TestClock.day(0, hour: 19), TestClock.day(1, hour: 19), TestClock.day(2, hour: 19)])
        XCTAssertEqual(plan.map(\.id), ["streak-reminder-0", "streak-reminder-1", "streak-reminder-2"])
    }

    func testSkipsTodayWhenEveryDeckIsDone() {
        let plan = StreakReminderPlanner.plan(
            decks: [deck(streak: 3, done: true), deck("Niemiecki", streak: 1, done: true)],
            minutes: at19, now: TestClock.day(0), days: 3, calendar: cal
        )
        XCTAssertEqual(plan.first?.date, TestClock.day(1, hour: 19))
        XCTAssertEqual(plan.count, 2)
    }

    func testRemindsTodayWhenAnyDeckIsNotDone() {
        let plan = StreakReminderPlanner.plan(
            decks: [deck(streak: 3, done: true), deck("Niemiecki", streak: 1, done: false, due: 4)],
            minutes: at19, now: TestClock.day(0), days: 1, calendar: cal
        )
        XCTAssertEqual(plan.count, 1)
        XCTAssertTrue(plan[0].body.contains("Niemiecki"), plan[0].body)
        XCTAssertTrue(plan[0].body.contains("4 fiszki"), plan[0].body)
    }

    func testSkipsTodayWhenTimeAlreadyPassed() {
        let plan = StreakReminderPlanner.plan(decks: [deck()], minutes: at19, now: TestClock.day(0, hour: 20), days: 2, calendar: cal)
        XCTAssertEqual(plan.map(\.date), [TestClock.day(1, hour: 19)])
    }

    func testTodayMessageNamesLongestStreakAtRisk() {
        let content = StreakReminderPlanner.todayContent([
            deck("Hiszpański", streak: 2, due: 3),
            deck("Angielski", streak: 7, due: 9),
        ])
        XCTAssertEqual(content.title, "🔥 Nie strać streaka")
        XCTAssertEqual(content.body, "„Angielski”: 7 dni z rzędu (i 1 inna grupa). Zostało 12 fiszek — nie przerwij serii.")
    }

    func testTodayMessageWithoutStreak() {
        let content = StreakReminderPlanner.todayContent([deck(due: 1)])
        XCTAssertEqual(content.title, "Czas na fiszki")
        XCTAssertEqual(content.body, "Na dziś czeka 1 fiszka. Zalicz dzień i zacznij streak.")
    }

    func testLaterMessageCountsStreakForward() {
        // Zaliczone dziś (5 dni łącznie z dziś) — jutro przed nauką seria wciąż ma 5 dni.
        XCTAssertTrue(StreakReminderPlanner.laterContent([deck(streak: 5, done: true)], daysFromNow: 1).body.contains("5 dni"))
        // Niezaliczone dziś (5 dni do wczoraj) — jutro, po zaliczeniu dzisiaj, będzie 6 dni.
        XCTAssertTrue(StreakReminderPlanner.laterContent([deck(streak: 5, done: false)], daysFromNow: 1).body.contains("6 dni"))
    }
}
