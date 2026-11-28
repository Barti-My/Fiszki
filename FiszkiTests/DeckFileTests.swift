import XCTest
@testable import Fiszki

final class DeckFileTests: XCTestCase {
    private func decode(_ json: String, fallback: String = "Plik") throws -> [DeckFile] {
        try DeckFileCodec.decode(Data(json.utf8), fallbackName: fallback)
    }

    func testSingleDeck() throws {
        let decks = try decode(#"{ "name": "Angielski", "emoji": "🇬🇧", "cards": [ { "front": "dog", "back": "pies" } ] }"#)
        XCTAssertEqual(decks, [DeckFile(name: "Angielski", emoji: "🇬🇧", cards: [CardFile(front: "dog", back: "pies")])])
    }

    func testArrayOfDecks() throws {
        let decks = try decode("""
        [
          { "name": "A", "cards": [ { "front": "1", "back": "jeden" } ] },
          { "name": "B", "cards": [ { "front": "2", "back": "dwa" } ] }
        ]
        """)
        XCTAssertEqual(decks.map(\.name), ["A", "B"])
        XCTAssertNil(decks[0].emoji)
    }

    func testAlternativeKeys() throws {
        let decks = try decode(#"{ "name": "X", "cards": [ { "word": "cat", "translation": "kot" }, { "question": "2+2", "answer": "4" } ] }"#)
        XCTAssertEqual(decks[0].cards, [CardFile(front: "cat", back: "kot"), CardFile(front: "2+2", back: "4")])
    }

    func testTrimsAndSkipsEmptyAndDuplicates() throws {
        let decks = try decode("""
        { "name": "  Niemiecki ", "cards": [
          { "front": " Hund ", "back": "pies" },
          { "front": "hund", "back": "Pies" },
          { "front": "", "back": "nic" },
          { "front": "Katze", "back": "   " },
          { "front": "Haus", "back": "dom" }
        ] }
        """)
        XCTAssertEqual(decks[0].name, "Niemiecki")
        XCTAssertEqual(decks[0].cards, [CardFile(front: "Hund", back: "pies"), CardFile(front: "Haus", back: "dom")])
    }

    func testMissingNameUsesFallback() throws {
        let decks = try decode(#"{ "cards": [ { "front": "a", "back": "b" } ] }"#, fallback: "slowka")
        XCTAssertEqual(decks[0].name, "slowka")
    }

    func testByteOrderMarkIsAccepted() throws {
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(Data(#"{ "name": "BOM", "cards": [ { "front": "a", "back": "b" } ] }"#.utf8))
        XCTAssertEqual(try DeckFileCodec.decode(data).first?.name, "BOM")
    }

    private func assertInvalidJSON(_ error: Error, file: StaticString = #filePath, line: UInt = #line) {
        guard let fileError = error as? DeckFileError, case .invalidJSON = fileError else {
            return XCTFail("Oczekiwano invalidJSON, otrzymano \(error)", file: file, line: line)
        }
    }

    func testInvalidJSONThrows() {
        XCTAssertThrowsError(try decode(#"{ "name": "A", "cards": [ { "front": "a", "back": "b" }, ] "#)) { error in
            self.assertInvalidJSON(error)
        }
        XCTAssertThrowsError(try decode("dog;pies")) { error in
            self.assertInvalidJSON(error)
        }
    }

    func testCardWithoutBackThrows() {
        XCTAssertThrowsError(try decode(#"{ "name": "A", "cards": [ { "front": "a" } ] }"#)) { error in
            self.assertInvalidJSON(error)
        }
    }

    func testNoCardsThrows() {
        XCTAssertThrowsError(try decode(#"{ "name": "Pusta", "cards": [] }"#)) { error in
            XCTAssertEqual(error as? DeckFileError, .noCards)
        }
    }

    func testRoundTrip() throws {
        let original = DeckFile(name: "Hiszpański", emoji: "🇪🇸", cards: [CardFile(front: "hola", back: "cześć"), CardFile(front: "gato", back: "kot")])
        let data = try DeckFileCodec.encode([original])
        XCTAssertEqual(try DeckFileCodec.decode(data), [original])
    }

    func testSampleDataIsValid() throws {
        let decks = try DeckFileCodec.decode(Data(SampleData.json.utf8))
        XCTAssertEqual(decks.count, 1)
        XCTAssertGreaterThan(decks[0].cards.count, 5)
    }
}
