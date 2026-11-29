import XCTest
import SwiftData
@testable import Fiszki

final class StudySessionTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!
    private let cal = TestClock.calendar
    private let now = TestClock.noon

    override func setUpWithError() throws {
        container = try ModelContainer(
            for: Deck.self, Card.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
    }

    override func tearDown() {
        context = nil
        container = nil
    }

    private func makeDeck(cards: Int, newPerDay: Int = 20) throws -> Deck {
        let file = DeckFile(name: "Test", cards: (0..<cards).map { CardFile(front: "f\($0)", back: "b\($0)") })
        try DeckImporter.importDecks([file], into: context, now: now.addingTimeInterval(-3_600))
        let deck = try XCTUnwrap(try context.fetch(FetchDescriptor<Deck>()).first)
        deck.newPerDay = newPerDay
        return deck
    }

    private func session(_ deck: Deck, extra: Bool = false, at date: Date? = nil) -> StudySession {
        StudySession(deck: deck, extra: extra, now: date ?? now, scheduler: Scheduler(calendar: cal), calendar: cal)
    }

    func testFinishingAllCardsCompletesStreak() throws {
        let deck = try makeDeck(cards: 2)
        let s = session(deck)
        XCTAssertEqual(s.remaining, 2)
        XCTAssertEqual(s.current?.front, "f0", "nowe fiszki w kolejności z pliku")

        s.rate(.easy, now: now)
        XCTAssertFalse(s.finished)
        s.rate(.easy, now: now)

        XCTAssertTrue(s.finished)
        XCTAssertTrue(s.dayCompleted)
        XCTAssertEqual(s.streakBefore, 0)
        XCTAssertEqual(s.streakAfter, 1)
        XCTAssertEqual(deck.currentStreak, 1)
        XCTAssertEqual(deck.counts(now: now, calendar: cal).total, 0)
    }

    func testAgainBringsCardBackInSameSession() throws {
        let deck = try makeDeck(cards: 1)
        let s = session(deck)
        let card = try XCTUnwrap(s.current)

        s.rate(.again, now: now)
        XCTAssertFalse(s.finished)
        XCTAssertTrue(s.current === card, "fiszka „Znowu” wraca w tej samej sesji")

        s.rate(.good, now: now.addingTimeInterval(60))
        XCTAssertTrue(s.current === card)
        s.rate(.good, now: now.addingTimeInterval(700))

        XCTAssertTrue(s.finished)
        XCTAssertEqual(s.reviewed, 3)
        XCTAssertEqual(s.cardsStudied, 1, "Ta sama fiszka liczy się raz")
        XCTAssertEqual(card.phase, .review)
        XCTAssertEqual(deck.currentStreak, 1)
    }

    func testDailyNewLimit() throws {
        let deck = try makeDeck(cards: 5, newPerDay: 2)
        let s = session(deck)
        XCTAssertEqual(s.remaining, 2)
        s.rate(.easy, now: now)
        s.rate(.easy, now: now)
        XCTAssertTrue(s.finished)
        XCTAssertEqual(deck.newRemainingToday(now: now, calendar: cal), 0)
        XCTAssertTrue(s.dayCompleted, "limit nowych wyczerpany = dzień zaliczony")

        // Następnego dnia znowu są nowe fiszki do nauki.
        XCTAssertEqual(deck.newRemainingToday(now: TestClock.day(1), calendar: cal), 2)
    }

    func testClosingEarlyDoesNotCompleteDay() throws {
        let deck = try makeDeck(cards: 3)
        let s = session(deck)
        s.rate(.good, now: now)
        XCTAssertFalse(s.finished)
        XCTAssertEqual(deck.currentStreak, 0)
    }

    func testStreakAcrossDays() throws {
        let deck = try makeDeck(cards: 1)
        let day0 = session(deck)
        day0.rate(.easy, now: now) // nowa + „Łatwe” = powtórka jutro
        XCTAssertEqual(deck.currentStreak, 1)

        // Dzień 1: fiszka wraca w zwykłej sesji.
        let day1Time = TestClock.day(1)
        XCTAssertTrue(deck.hasWorkToday(now: day1Time, calendar: cal))
        let day1 = session(deck, at: day1Time)
        XCTAssertEqual(day1.remaining, 1)
        day1.rate(.good, now: day1Time) // powtórka za 3 dni
        XCTAssertTrue(day1.finished)
        XCTAssertEqual(deck.currentStreak, 2)

        // Dzień 2: nic nie zalega — ćwiczenie dodatkowe zalicza dzień.
        let day2Time = TestClock.day(2)
        XCTAssertFalse(deck.hasWorkToday(now: day2Time, calendar: cal))
        let day2 = session(deck, extra: true, at: day2Time)
        XCTAssertEqual(day2.remaining, 1)
        day2.rate(.good, now: day2Time)
        XCTAssertTrue(day2.finished)
        XCTAssertEqual(deck.currentStreak, 3)
        XCTAssertEqual(day2.streakAfter, 3)
    }

    func testOrderedStaysInFileOrder() throws {
        let deck = try makeDeck(cards: 5, newPerDay: 2)
        let s = StudySession(deck: deck, now: now, scheduler: Scheduler(calendar: cal), calendar: cal,
                             shuffle: { $0.reversed() })
        XCTAssertEqual(s.current?.front, "f0", "„Po kolei” nie miesza")
    }

    func testShuffledPicksNewCardsFromWholeDeck() throws {
        let deck = try makeDeck(cards: 5, newPerDay: 2)
        deck.shuffled = true
        let s = StudySession(deck: deck, now: now, scheduler: Scheduler(calendar: cal), calendar: cal,
                             shuffle: { $0.reversed() })
        XCTAssertEqual(s.remaining, 2)
        // Losowanie z całej grupy: [f4, f3] z odwróconej listy, potem odwrócone przy mieszaniu z powtórkami.
        let first = try XCTUnwrap(s.current?.front)
        s.rate(.easy, now: now)
        let second = try XCTUnwrap(s.current?.front)
        XCTAssertEqual(Set([first, second]), ["f4", "f3"])
    }

    func testUnlimitedNewCards() throws {
        let deck = try makeDeck(cards: 30, newPerDay: 5)
        deck.newUnlimited = true
        XCTAssertEqual(deck.counts(now: now, calendar: cal).new, 30)
        XCTAssertEqual(session(deck).remaining, 30)
    }

    func testMoreNewWordsAfterDayDone() throws {
        let deck = try makeDeck(cards: 15, newPerDay: 2)
        let day = session(deck)
        day.rate(.easy, now: now)
        day.rate(.easy, now: now)
        XCTAssertTrue(day.dayCompleted)
        XCTAssertEqual(deck.currentStreak, 1)

        let more = StudySession(deck: deck, moreNew: true, now: now, scheduler: Scheduler(calendar: cal), calendar: cal)
        XCTAssertTrue(more.isMoreNew)
        XCTAssertFalse(more.isExtra)
        XCTAssertEqual(more.remaining, StudyDefaults.moreNewSessionSize, "ponad dzienny limit")
        XCTAssertEqual(more.current?.front, "f2", "kolejne słowa, nie te same co dziś")
        for _ in 0..<StudyDefaults.moreNewSessionSize { more.rate(.easy, now: now) }
        XCTAssertTrue(more.finished)
        XCTAssertEqual(deck.newCardsSorted.count, 3)
        XCTAssertEqual(deck.currentStreak, 1, "streak nie rośnie drugi raz tego samego dnia")
        XCTAssertTrue(more.dayCompleted)
    }

    func testImportMergesIntoExistingDeck() throws {
        let deck = try makeDeck(cards: 2)
        let file = DeckFile(name: "test", cards: [CardFile(front: "f0", back: "b0"), CardFile(front: "nowa", back: "fiszka")])
        let summary = try DeckImporter.importDecks([file], into: context, now: now)
        XCTAssertEqual(summary.decksCreated, 0)
        XCTAssertEqual(summary.decksUpdated, 1)
        XCTAssertEqual(summary.cardsAdded, 1)
        XCTAssertEqual(summary.cardsSkipped, 1)
        XCTAssertEqual(deck.cards.count, 3)
    }

    func testImportCardsIntoChosenDeck() throws {
        let deck = try makeDeck(cards: 2)
        let other = DeckFile(name: "Inna nazwa", cards: [CardFile(front: "f0", back: "b0"), CardFile(front: "nowa", back: "fiszka")])
        let second = DeckFile(name: "Druga", cards: [CardFile(front: "NOWA", back: "Fiszka"), CardFile(front: "druga", back: "nowa")])

        let summary = try DeckImporter.importCards([other, second], into: deck, context: context, now: now)

        XCTAssertEqual(summary.decksCreated, 0)
        XCTAssertEqual(summary.cardsAdded, 2)
        XCTAssertEqual(summary.cardsSkipped, 2, "duplikaty z grupy i między plikami są pomijane")
        XCTAssertEqual(try context.fetch(FetchDescriptor<Deck>()).count, 1, "nie powstaje nowa grupa")
        XCTAssertEqual(
            deck.cards.sorted { $0.createdAt < $1.createdAt }.map(\.front),
            ["f0", "f1", "nowa", "druga"],
            "nowe fiszki na końcu, w kolejności z pliku"
        )
        XCTAssertFalse(summary.message.contains("grupy"), summary.message)
    }

    func testDirectionForwardAndReverse() throws {
        let deck = try makeDeck(cards: 1)
        let forward = session(deck)
        XCTAssertEqual(forward.question, "f0")
        XCTAssertEqual(forward.answer, "b0")

        deck.direction = .reverse
        let reverse = session(deck)
        XCTAssertTrue(reverse.reversed)
        XCTAssertEqual(reverse.question, "b0")
        XCTAssertEqual(reverse.answer, "f0")
        reverse.rate(.easy, now: now)
        XCTAssertTrue(reverse.finished)
        XCTAssertEqual(deck.cards[0].phase, .review, "postęp wspólny dla obu kierunków")
    }

    func testDirectionMixedPicksPerCard() throws {
        let deck = try makeDeck(cards: 3)
        deck.direction = .mixed
        var flips = [true, false, true].makeIterator()
        let s = StudySession(deck: deck, now: now, scheduler: Scheduler(calendar: cal), calendar: cal,
                             randomBool: { flips.next() ?? false })

        XCTAssertEqual(s.question, "b0")
        s.reveal()
        XCTAssertEqual(s.question, "b0", "kierunek nie zmienia się po odkryciu")
        s.rate(.easy, now: now)
        XCTAssertEqual(s.question, "f1")
        s.rate(.easy, now: now)
        XCTAssertEqual(s.question, "b2")
        XCTAssertEqual(s.answer, "f2")
    }

    // MARK: - Cofanie

    func testUndoRestoresCardAndSession() throws {
        let deck = try makeDeck(cards: 3)
        let s = session(deck)
        XCTAssertFalse(s.canUndo)
        let first = try XCTUnwrap(s.current)
        let before = first.srs

        s.reveal()
        s.rate(.easy, now: now)
        XCTAssertTrue(s.canUndo)
        XCTAssertEqual(s.current?.front, "f1")
        XCTAssertEqual(deck.newStudiedCount, 1)

        s.undo()
        XCTAssertTrue(s.current === first)
        XCTAssertTrue(s.showAnswer, "po cofnięciu od razu widać odpowiedź i oceny")
        XCTAssertEqual(first.srs, before)
        XCTAssertNil(first.lastReviewed)
        XCTAssertEqual(s.reviewed, 0)
        XCTAssertEqual(s.cardsStudied, 0)
        XCTAssertEqual(s.ratingCounts, [:])
        XCTAssertEqual(s.remaining, 3)
        XCTAssertEqual(deck.newStudiedCount, 0, "nowe słowo nie liczy się do dziennego limitu")
        XCTAssertFalse(s.canUndo)

        s.rate(.good, now: now)
        XCTAssertEqual(s.ratingCounts[.good], 1)
        XCTAssertNil(s.ratingCounts[.easy])
    }

    func testUndoSeveralStepsInOrder() throws {
        let deck = try makeDeck(cards: 3)
        let s = session(deck)
        s.rate(.easy, now: now)
        s.rate(.again, now: now)
        XCTAssertEqual(s.remaining, 2)

        s.undo()
        XCTAssertEqual(s.current?.front, "f1")
        s.undo()
        XCTAssertEqual(s.current?.front, "f0")
        XCTAssertEqual(s.remaining, 3)
        XCTAssertFalse(s.canUndo)
        XCTAssertTrue(deck.cards.allSatisfy { $0.phase == .new })
    }

    func testUndoAfterFinishReopensSessionAndRevertsStreak() throws {
        let deck = try makeDeck(cards: 1)
        let s = session(deck)
        s.rate(.easy, now: now)
        XCTAssertTrue(s.finished)
        XCTAssertEqual(deck.currentStreak, 1)

        s.undo()
        XCTAssertFalse(s.finished)
        XCTAssertFalse(s.dayCompleted)
        XCTAssertEqual(s.streakAfter, 0)
        XCTAssertEqual(deck.currentStreak, 0)
        XCTAssertNil(deck.lastCompletedDay)

        s.rate(.good, now: now)
        s.rate(.good, now: now.addingTimeInterval(700))
        XCTAssertTrue(s.finished)
        XCTAssertEqual(deck.currentStreak, 1)
    }

    // MARK: - Kolory fiszek

    func testCardColorIsStable() throws {
        let deck = try makeDeck(cards: 3)
        let first = session(deck)
        let card = try XCTUnwrap(first.current)
        let color = first.colorIndex
        XCTAssertEqual(color, StudySession.noteColor(for: card))

        let second = session(deck)
        XCTAssertTrue(second.current === card)
        XCTAssertEqual(second.colorIndex, color, "ta sama fiszka ma zawsze ten sam kolor")
    }

    func testConsecutiveCardsHaveDifferentColors() throws {
        let deck = try makeDeck(cards: 20)
        let s = session(deck)
        var colors = [s.colorIndex]
        while !s.finished {
            s.rate(.easy, now: now)
            if !s.finished { colors.append(s.colorIndex) }
        }
        XCTAssertEqual(colors.count, 20)
        for (a, b) in zip(colors, colors.dropFirst()) {
            XCTAssertNotEqual(a, b, "dwie kolejne fiszki nie mają tego samego koloru: \(colors)")
        }
        XCTAssertTrue(colors.allSatisfy { (0..<Theme.deckPaletteCount).contains($0) })
        XCTAssertGreaterThan(Set(colors).count, 2, "kolory się zmieniają")
    }

    func testUndoRestoresColor() throws {
        let deck = try makeDeck(cards: 3)
        let s = session(deck)
        let color = s.colorIndex
        s.rate(.easy, now: now)
        s.rate(.easy, now: now)
        s.undo()
        s.undo()
        XCTAssertEqual(s.current?.front, "f0")
        XCTAssertEqual(s.colorIndex, color)
    }

    func testDirectionIsSavedOnDeck() throws {
        let deck = try makeDeck(cards: 1)
        XCTAssertEqual(deck.direction, .forward)
        deck.direction = .mixed
        try context.save()
        XCTAssertEqual(try context.fetch(FetchDescriptor<Deck>()).first?.direction, .mixed)
    }

    func testExportRoundTrip() throws {
        let deck = try makeDeck(cards: 3)
        let exported = DeckImporter.export(deck)
        XCTAssertEqual(exported.cards.map(\.front), ["f0", "f1", "f2"])
        let data = try DeckFileCodec.encode([exported])
        XCTAssertEqual(try DeckFileCodec.decode(data).first?.cards.count, 3)
    }
}
