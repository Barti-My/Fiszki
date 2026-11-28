import XCTest
@testable import Fiszki

final class SchedulerTests: XCTestCase {
    private let now = TestClock.noon
    private let scheduler = Scheduler(config: SchedulerConfig(), calendar: TestClock.calendar)

    private func newCard() -> SRSState { SRSState(due: now) }

    private func review(interval: Double, ease: Double = 2.5) -> SRSState {
        SRSState(phase: .review, ease: ease, intervalDays: interval, stepIndex: 0, due: now, reps: 5, lapses: 0)
    }

    // MARK: Nowe fiszki

    func testNewAgainGoesToFirstStep() {
        let s = scheduler.schedule(newCard(), rating: .again, now: now)
        XCTAssertEqual(s.phase, .learning)
        XCTAssertEqual(s.stepIndex, 0)
        XCTAssertEqual(s.due, now.addingTimeInterval(60))
        XCTAssertEqual(s.reps, 1)
    }

    func testNewHardUsesAverageOfFirstTwoSteps() {
        let s = scheduler.schedule(newCard(), rating: .hard, now: now)
        XCTAssertEqual(s.phase, .learning)
        XCTAssertEqual(s.due, now.addingTimeInterval(330))
    }

    func testNewGoodMovesToNextStep() {
        let s = scheduler.schedule(newCard(), rating: .good, now: now)
        XCTAssertEqual(s.phase, .learning)
        XCTAssertEqual(s.stepIndex, 1)
        XCTAssertEqual(s.due, now.addingTimeInterval(600))
    }

    func testNewEasyGraduatesWithEasyInterval() {
        let s = scheduler.schedule(newCard(), rating: .easy, now: now)
        XCTAssertEqual(s.phase, .review)
        XCTAssertEqual(s.intervalDays, 4)
        XCTAssertEqual(s.due, TestClock.startOfDay(4))
    }

    func testLearningGoodOnLastStepGraduates() {
        var s = scheduler.schedule(newCard(), rating: .good, now: now)
        s = scheduler.schedule(s, rating: .good, now: now.addingTimeInterval(600))
        XCTAssertEqual(s.phase, .review)
        XCTAssertEqual(s.intervalDays, 1)
        XCTAssertEqual(s.due, TestClock.startOfDay(1))
        XCTAssertEqual(s.ease, 2.5)
    }

    func testLearningAgainResetsToFirstStep() {
        var s = scheduler.schedule(newCard(), rating: .good, now: now)
        s = scheduler.schedule(s, rating: .again, now: now)
        XCTAssertEqual(s.phase, .learning)
        XCTAssertEqual(s.stepIndex, 0)
        XCTAssertEqual(s.due, now.addingTimeInterval(60))
    }

    // MARK: Powtórki

    func testReviewGoodMultipliesByEase() {
        let s = scheduler.schedule(review(interval: 10), rating: .good, now: now)
        XCTAssertEqual(s.phase, .review)
        XCTAssertEqual(s.intervalDays, 25)
        XCTAssertEqual(s.ease, 2.5)
        XCTAssertEqual(s.due, TestClock.startOfDay(25))
    }

    func testReviewHardLowersEase() {
        let s = scheduler.schedule(review(interval: 10), rating: .hard, now: now)
        XCTAssertEqual(s.intervalDays, 12)
        XCTAssertEqual(s.ease, 2.35, accuracy: 0.0001)
    }

    func testReviewEasyRaisesEaseAndAddsBonus() {
        let s = scheduler.schedule(review(interval: 10), rating: .easy, now: now)
        XCTAssertEqual(s.intervalDays, 33)
        XCTAssertEqual(s.ease, 2.65, accuracy: 0.0001)
    }

    func testReviewAgainIsLapse() {
        let s = scheduler.schedule(review(interval: 10), rating: .again, now: now)
        XCTAssertEqual(s.phase, .relearning)
        XCTAssertEqual(s.lapses, 1)
        XCTAssertEqual(s.intervalDays, 5)
        XCTAssertEqual(s.ease, 2.3, accuracy: 0.0001)
        XCTAssertEqual(s.due, now.addingTimeInterval(600))
    }

    func testRelearningGoodReturnsToReview() {
        var s = scheduler.schedule(review(interval: 10), rating: .again, now: now)
        s = scheduler.schedule(s, rating: .good, now: now.addingTimeInterval(600))
        XCTAssertEqual(s.phase, .review)
        XCTAssertEqual(s.intervalDays, 5)
        XCTAssertEqual(s.due, TestClock.startOfDay(5))
    }

    func testEaseNeverDropsBelowMinimum() {
        var s = review(interval: 3, ease: 1.3)
        s = scheduler.schedule(s, rating: .hard, now: now)
        XCTAssertEqual(s.ease, 1.3, accuracy: 0.0001)
        s = scheduler.schedule(s, rating: .again, now: now)
        XCTAssertEqual(s.ease, 1.3, accuracy: 0.0001)
    }

    func testIntervalsAreStrictlyIncreasingByRating() {
        for interval in [1.0, 2, 7, 30, 120] {
            for ease in [1.3, 2.0, 2.5, 3.0] {
                let p = scheduler.preview(review(interval: interval, ease: ease), now: now)
                let hard = p[.hard]!.intervalDays
                let good = p[.good]!.intervalDays
                let easy = p[.easy]!.intervalDays
                XCTAssertGreaterThan(hard, interval, "hard > obecny dla \(interval)/\(ease)")
                XCTAssertGreaterThan(good, hard, "good > hard dla \(interval)/\(ease)")
                XCTAssertGreaterThan(easy, good, "easy > good dla \(interval)/\(ease)")
            }
        }
    }

    func testIntervalIsCappedAtMaximum() {
        let s = scheduler.schedule(review(interval: 30_000, ease: 3), rating: .easy, now: now)
        XCTAssertEqual(s.intervalDays, 36_500)
    }

    // MARK: Podpisy przycisków

    func testLabelsForNewCard() {
        let labels = scheduler.intervalLabels(newCard(), now: now)
        XCTAssertEqual(labels[.again], "1 min")
        XCTAssertEqual(labels[.hard], "6 min")
        XCTAssertEqual(labels[.good], "10 min")
        XCTAssertEqual(labels[.easy], "4 d")
    }

    func testLabelsForReviewCard() {
        let labels = scheduler.intervalLabels(review(interval: 10), now: now)
        XCTAssertEqual(labels[.again], "10 min")
        XCTAssertEqual(labels[.hard], "12 d")
        XCTAssertEqual(labels[.good], "25 d")
    }
}
