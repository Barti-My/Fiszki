import XCTest
@testable import Fiszki

final class StreakLogicTests: XCTestCase {
    private let cal = TestClock.calendar

    func testFirstCompletionStartsStreak() {
        let s = StreakLogic.completing(StreakState(), on: TestClock.day(0), calendar: cal)
        XCTAssertEqual(s.current, 1)
        XCTAssertEqual(s.best, 1)
        XCTAssertEqual(s.lastCompletedDay, TestClock.startOfDay(0))
    }

    func testConsecutiveDaysIncrease() {
        var s = StreakState()
        for offset in 0..<5 {
            s = StreakLogic.completing(s, on: TestClock.day(offset), calendar: cal)
        }
        XCTAssertEqual(s.current, 5)
        XCTAssertEqual(s.best, 5)
    }

    func testSameDayDoesNotChangeStreak() {
        var s = StreakLogic.completing(StreakState(), on: TestClock.day(0, hour: 8), calendar: cal)
        s = StreakLogic.completing(s, on: TestClock.day(0, hour: 22), calendar: cal)
        XCTAssertEqual(s.current, 1)
    }

    func testGapResetsButKeepsBest() {
        var s = StreakState()
        for offset in 0..<3 {
            s = StreakLogic.completing(s, on: TestClock.day(offset), calendar: cal)
        }
        s = StreakLogic.completing(s, on: TestClock.day(5), calendar: cal)
        XCTAssertEqual(s.current, 1)
        XCTAssertEqual(s.best, 3)
    }

    func testMidnightBoundaryCountsAsNextDay() {
        var s = StreakLogic.completing(StreakState(), on: TestClock.day(0, hour: 23, minute: 59), calendar: cal)
        s = StreakLogic.completing(s, on: TestClock.day(1, hour: 0, minute: 1), calendar: cal)
        XCTAssertEqual(s.current, 2)
    }

    func testDisplayedStreak() {
        let s = StreakState(current: 4, best: 6, lastCompletedDay: TestClock.startOfDay(0))
        XCTAssertEqual(StreakLogic.displayed(s, now: TestClock.day(0), calendar: cal), 4)
        XCTAssertEqual(StreakLogic.displayed(s, now: TestClock.day(1), calendar: cal), 4, "wczoraj zaliczony — streak trwa")
        XCTAssertEqual(StreakLogic.displayed(s, now: TestClock.day(2), calendar: cal), 0, "przerwa — streak przerwany")
        XCTAssertEqual(StreakLogic.displayed(StreakState(), now: TestClock.day(0), calendar: cal), 0)
    }

    func testIsDone() {
        let s = StreakState(current: 1, best: 1, lastCompletedDay: TestClock.startOfDay(0))
        XCTAssertTrue(StreakLogic.isDone(s, on: TestClock.day(0, hour: 20), calendar: cal))
        XCTAssertFalse(StreakLogic.isDone(s, on: TestClock.day(1), calendar: cal))
    }
}
