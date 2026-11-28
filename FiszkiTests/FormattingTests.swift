import XCTest
@testable import Fiszki

final class FormattingTests: XCTestCase {
    private let cal = TestClock.calendar

    func testUntil() {
        let now = TestClock.day(0, hour: 14)
        XCTAssertEqual(IntervalFormatter.until(now.addingTimeInterval(-5), now: now, calendar: cal), "teraz")
        XCTAssertEqual(IntervalFormatter.until(now.addingTimeInterval(600), now: now, calendar: cal), "za 10 min")
        XCTAssertEqual(IntervalFormatter.until(TestClock.startOfDay(1), now: now, calendar: cal), "jutro")
        XCTAssertEqual(IntervalFormatter.until(TestClock.startOfDay(4), now: now, calendar: cal), "za 4 d")
    }

    func testPolishPlurals() {
        XCTAssertEqual(PL.cards(1), "1 fiszka")
        XCTAssertEqual(PL.cards(3), "3 fiszki")
        XCTAssertEqual(PL.cards(5), "5 fiszek")
        XCTAssertEqual(PL.cards(12), "12 fiszek")
        XCTAssertEqual(PL.cards(22), "22 fiszki")
        XCTAssertEqual(PL.days(1), "1 dzień")
        XCTAssertEqual(PL.days(2), "2 dni")
    }
}
