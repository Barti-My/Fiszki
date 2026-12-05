import XCTest

/// Testy przechodzą przez aplikację tak jak użytkownik i zapisują zrzuty ekranu.
final class FiszkiUITests: XCTestCase {
    private let sampleDeck = "deck-Angielski — podstawy"
    private let sampleCount = 12

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    // MARK: - Pomocnicze

    @MainActor
    private func launch(dark: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments += ["-ui-testing", dark ? "-ui-dark" : "-ui-light", "-AppleLanguages", "(pl)", "-AppleLocale", "pl_PL"]
        app.launch()
        return app
    }

    @MainActor
    private func snap(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    @MainActor
    private func element(_ app: XCUIApplication, _ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    @MainActor
    private func flashcard(_ app: XCUIApplication, showing label: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "identifier == 'flashcard' AND label == %@", label))
            .firstMatch
    }

    @MainActor
    private func tap(_ app: XCUIApplication, _ identifier: String, file: StaticString = #filePath, line: UInt = #line) {
        let el = element(app, identifier)
        XCTAssertTrue(el.waitForExistence(timeout: 5), "Brak elementu \(identifier)", file: file, line: line)
        el.tap()
    }

    @MainActor
    private func addSampleDeck(_ app: XCUIApplication) {
        tap(app, "sampleDeckButton")
        XCTAssertTrue(element(app, sampleDeck).waitForExistence(timeout: 5))
    }

    @MainActor
    private func revealAndRate(_ app: XCUIApplication, _ rating: String) {
        tap(app, "revealButton")
        tap(app, "rate-\(rating)")
    }

    // MARK: - Testy

    /// Pełna sesja: przykładowa grupa → nauka → oceny z interwałami → podsumowanie ze streakiem.
    @MainActor
    func testStudySessionCompletesDayAndStartsStreak() throws {
        let app = launch()
        XCTAssertTrue(element(app, "sampleDeckButton").waitForExistence(timeout: 10))
        snap("01-pusty-start")

        addSampleDeck(app)
        let tile = element(app, sampleDeck)
        XCTAssertTrue(tile.label.contains("\(sampleCount) nowe"), "Kafelek: \(tile.label)")
        snap("02-lista-grup")

        tile.tap()
        let study = element(app, "studyButton")
        XCTAssertTrue(study.waitForExistence(timeout: 5))
        XCTAssertTrue(study.label.contains("\(sampleCount)"), "Przycisk nauki: \(study.label)")
        snap("03-szczegoly-grupy")

        study.tap()
        XCTAssertTrue(flashcard(app, showing: "dog").waitForExistence(timeout: 5), "Pierwsza fiszka to „dog”")
        snap("04-pytanie")

        tap(app, "revealButton")
        let again = element(app, "rate-again")
        XCTAssertTrue(again.waitForExistence(timeout: 5))
        XCTAssertTrue(flashcard(app, showing: "dog: pies").waitForExistence(timeout: 3), "Odpowiedź widoczna po odkryciu")
        // Podpisy interwałów dla nowej fiszki
        XCTAssertTrue(again.label.hasSuffix("1 min"), again.label)
        XCTAssertTrue(element(app, "rate-hard").label.hasSuffix("6 min"), element(app, "rate-hard").label)
        XCTAssertTrue(element(app, "rate-good").label.hasSuffix("10 min"), element(app, "rate-good").label)
        XCTAssertTrue(element(app, "rate-easy").label.hasSuffix("1 d"), element(app, "rate-easy").label)
        sleep(1)
        snap("05-odpowiedz-i-oceny")

        // „Znowu” na pierwszej fiszce — przechodzimy dalej, fiszka wróci jeszcze w tej sesji.
        again.tap()
        XCTAssertTrue(flashcard(app, showing: "cat").waitForExistence(timeout: 5), "Po „Znowu” następna fiszka")

        // Pozostałe fiszki „Łatwe”, aż wróci „dog”.
        var rated = 0
        while !flashcard(app, showing: "dog").waitForExistence(timeout: 1) {
            revealAndRate(app, "easy")
            rated += 1
            XCTAssertLessThan(rated, sampleCount, "Fiszka „Znowu” nie wróciła w tej sesji")
        }
        tap(app, "revealButton")
        let goodLabel = element(app, "rate-good").label
        XCTAssertTrue(goodLabel.hasSuffix("10 min"), "Druga ocena w nauce: \(goodLabel)")
        tap(app, "rate-good")

        // Dokończenie sesji: „dog” → Dobrze (ukończenie nauki), reszta → Łatwe.
        let headline = element(app, "summaryHeadline")
        var steps = 0
        while !headline.waitForExistence(timeout: 1) {
            let isDog = flashcard(app, showing: "dog").exists
            revealAndRate(app, isDog ? "good" : "easy")
            steps += 1
            XCTAssertLessThan(steps, 20, "Sesja się nie kończy")
        }

        // Podsumowanie
        XCTAssertTrue(headline.label.contains("Streak rośnie"), headline.label)
        let studiedText = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Przerobiono 12 fiszek (")).firstMatch
        XCTAssertTrue(studiedText.exists, "Podsumowanie liczy różne fiszki, nie odpowiedzi")
        sleep(2)
        XCTAssertEqual(element(app, "summaryStreak").label, "1")
        snap("06-podsumowanie")

        tap(app, "doneButton")
        XCTAssertTrue(element(app, "allDoneText").waitForExistence(timeout: 5))
        let badge = element(app, "streakBadge")
        XCTAssertTrue(badge.label.contains("dziś zaliczony"), badge.label)
        snap("07-grupa-zaliczona")

        app.navigationBars.buttons["Fiszki"].tap()
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        XCTAssertTrue(tile.label.contains("Na dziś gotowe"), "Kafelek po sesji: \(tile.label)")
        snap("08-lista-po-nauce")
    }

    /// „Ćwicz dodatkowo” gdy nic nie zalega; streak nie rośnie drugi raz tego samego dnia.
    @MainActor
    func testExtraPracticeKeepsSameDayStreak() throws {
        let app = launch()
        addSampleDeck(app)
        element(app, sampleDeck).tap()
        tap(app, "studyButton")
        for _ in 0..<sampleCount {
            revealAndRate(app, "easy")
        }
        tap(app, "doneButton")

        tap(app, "extraStudyButton")
        XCTAssertTrue(element(app, "revealButton").waitForExistence(timeout: 5))
        tap(app, "revealButton")
        let good = element(app, "rate-good")
        XCTAssertTrue(good.waitForExistence(timeout: 5))
        XCTAssertTrue(good.label.hasSuffix("d"), "Powtórka liczona w dniach: \(good.label)")
        snap("09-cwiczenie-dodatkowe")
        good.tap()
        for _ in 1..<10 {
            revealAndRate(app, "good")
        }
        let headline = element(app, "summaryHeadline")
        XCTAssertTrue(headline.waitForExistence(timeout: 5))
        XCTAssertTrue(headline.label.contains("Streak: 1 dzień"), headline.label)
        snap("10-podsumowanie-dodatkowe")
    }

    /// Kierunek „Odwrotnie”: pytanie z tyłu fiszki (po polsku), odpowiedź z przodu.
    @MainActor
    func testReverseDirectionShowsBackFirst() throws {
        let app = launch()
        addSampleDeck(app)
        element(app, sampleDeck).tap()

        let reverse = app.buttons["Odwrotnie"]
        XCTAssertTrue(reverse.waitForExistence(timeout: 5))
        reverse.tap()
        XCTAssertTrue(reverse.isSelected)
        XCTAssertTrue(app.staticTexts["Pytanie: „pies” → odpowiedź: „dog”"].waitForExistence(timeout: 3))
        snap("20-kierunek-odwrotnie")

        tap(app, "studyButton")
        XCTAssertTrue(flashcard(app, showing: "pies").waitForExistence(timeout: 5), "Pytanie po polsku")
        tap(app, "revealButton")
        XCTAssertTrue(flashcard(app, showing: "pies: dog").waitForExistence(timeout: 3), "Odpowiedź po angielsku")
        snap("21-odwrotna-odpowiedz")
        tap(app, "rate-easy")
        tap(app, "closeStudyButton")

        // Wybór zostaje zapamiętany dla grupy.
        XCTAssertTrue(app.buttons["Odwrotnie"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Odwrotnie"].isSelected)
    }

    /// Cofnięcie oceny przywraca poprzednią fiszkę z odpowiedzią i licznik.
    @MainActor
    func testUndoLastRating() throws {
        let app = launch()
        addSampleDeck(app)
        element(app, sampleDeck).tap()
        tap(app, "studyButton")

        let undo = element(app, "undoButton")
        XCTAssertTrue(undo.waitForExistence(timeout: 5))
        XCTAssertFalse(undo.isEnabled, "na początku nie ma czego cofać")

        revealAndRate(app, "easy")
        XCTAssertEqual(element(app, "remainingCounter").label, "Pozostało: \(sampleCount - 1)")
        XCTAssertTrue(undo.isEnabled)
        undo.tap()

        XCTAssertTrue(element(app, "rate-good").waitForExistence(timeout: 3), "po cofnięciu widać od razu oceny")
        XCTAssertEqual(element(app, "remainingCounter").label, "Pozostało: \(sampleCount)")
        snap("22-cofanie")
        XCTAssertFalse(undo.isEnabled)
    }

    /// Przerwana sesja zapisuje postęp, ale nie zalicza dnia.
    @MainActor
    func testClosingSessionEarlyKeepsProgress() throws {
        let app = launch()
        addSampleDeck(app)
        element(app, sampleDeck).tap()
        tap(app, "studyButton")
        revealAndRate(app, "easy")
        revealAndRate(app, "easy")
        XCTAssertEqual(element(app, "remainingCounter").label, "Pozostało: \(sampleCount - 2)")
        tap(app, "closeStudyButton")

        let study = element(app, "studyButton")
        XCTAssertTrue(study.waitForExistence(timeout: 5))
        XCTAssertTrue(study.label.contains("\(sampleCount - 2)"), study.label)
        XCTAssertFalse(element(app, "streakBadge").label.contains("dziś zaliczony"))
    }

    /// Ręczne tworzenie grupy, dodawanie, podgląd i usuwanie fiszek.
    @MainActor
    func testCreateDeckAndManageCards() throws {
        let app = launch()
        tap(app, "createDeckButton")
        let name = element(app, "deckNameField")
        XCTAssertTrue(name.waitForExistence(timeout: 5))
        name.tap()
        name.typeText("Hiszpanski")
        snap("11-nowa-grupa")
        tap(app, "saveDeckButton")

        let tile = element(app, "deck-Hiszpanski")
        XCTAssertTrue(tile.waitForExistence(timeout: 5))
        tile.tap()
        tap(app, "addFirstCardButton")

        let front = element(app, "cardFrontField")
        let back = element(app, "cardBackField")
        XCTAssertTrue(front.waitForExistence(timeout: 5))
        front.tap()
        front.typeText("gato")
        back.tap()
        back.typeText("kot")
        snap("12-nowa-fiszka")
        tap(app, "saveAndNextButton")

        front.tap()
        front.typeText("perro")
        back.tap()
        back.typeText("pies")
        tap(app, "saveCardButton")

        // Fiszki są na dole listy, pod nagłówkiem grupy. Na małym ekranie drugi wiersz
        // jest poza ekranem, a lista nie tworzy niewidocznych wierszy — więc najpierw
        // przewijamy, a potem czekamy na oba wiersze.
        XCTAssertTrue(element(app, "saveCardButton").waitForNonExistence(timeout: 5), "Arkusz nowej fiszki zamknięty")
        let study = element(app, "studyButton")
        XCTAssertTrue(study.waitForExistence(timeout: 5))
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "label CONTAINS '2'"), object: study)], timeout: 5)
        app.collectionViews.firstMatch.swipeUp()
        let rows = app.descendants(matching: .any).matching(identifier: "cardRow")
        wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == 2"), object: rows)], timeout: 5)
        snap("13-grupa-z-fiszkami")

        // Edycja: arkusz z postępem fiszki
        rows.element(boundBy: 0).tap()
        XCTAssertTrue(app.staticTexts["Etap"].waitForExistence(timeout: 5), "Sekcja postępu w edycji fiszki")
        snap("14-edycja-fiszki")
        tap(app, "cancelCardButton")

        // Usuwanie przesunięciem. Pływające pole wyszukiwania przykrywa dół ekranu,
        // więc najpierw zamykamy arkusz i przewijamy listę, żeby wiersz był nad polem.
        XCTAssertTrue(element(app, "cancelCardButton").waitForNonExistence(timeout: 5), "Arkusz edycji zamknięty")
        app.collectionViews.firstMatch.swipeUp()
        let firstRow = rows.element(boundBy: 0)
        XCTAssertTrue(firstRow.waitForExistence(timeout: 5))
        firstRow.swipeLeft()
        // Przycisk pojawia się dopiero po animacji, więc czekamy na dowolną z nazw.
        let names = ["Usuń", "Delete"]
        let delete = app.buttons
            .matching(NSPredicate(format: "label IN %@ OR identifier IN %@", names, names))
            .firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 3), "Przycisk usuwania po przesunięciu")
        delete.tap()
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "count == 1"), object: rows)
        wait(for: [expectation], timeout: 5)
    }

    /// Zrzuty w trybie ciemnym.
    @MainActor
    func testDarkModeScreens() throws {
        let app = launch(dark: true)
        XCTAssertTrue(element(app, "sampleDeckButton").waitForExistence(timeout: 10))
        snap("15-ciemny-start")
        addSampleDeck(app)
        snap("16-ciemny-lista")
        element(app, sampleDeck).tap()
        XCTAssertTrue(element(app, "studyButton").waitForExistence(timeout: 5))
        snap("17-ciemny-szczegoly")
        tap(app, "studyButton")
        XCTAssertTrue(element(app, "revealButton").waitForExistence(timeout: 5))
        snap("18-ciemny-pytanie")
        tap(app, "revealButton")
        XCTAssertTrue(element(app, "rate-good").waitForExistence(timeout: 5))
        sleep(1)
        snap("19-ciemny-odpowiedz")
    }

    /// Ustawienia: przypomnienie o streaku i przykładowy plik JSON do skopiowania.
    @MainActor
    func testSettingsShowSampleJSON() throws {
        let app = launch()
        tap(app, "settingsButton")
        XCTAssertTrue(element(app, "reminderToggle").waitForExistence(timeout: 5))
        XCTAssertTrue(element(app, "sampleJSON").exists)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "\"cards\"")).firstMatch.exists)
        snap("20-ustawienia")

        tap(app, "copySampleButton")
        let copied = app.buttons.matching(NSPredicate(format: "identifier == 'copySampleButton' AND label CONTAINS 'Skopiowano'")).firstMatch
        XCTAssertTrue(copied.waitForExistence(timeout: 2))
        XCTAssertTrue(element(app, "downloadSampleButton").exists)

        tap(app, "settingsDoneButton")
        XCTAssertTrue(element(app, "sampleDeckButton").waitForExistence(timeout: 5))
    }
}
