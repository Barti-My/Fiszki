import Foundation

/// Przykładowa grupa dodawana przyciskiem „Dodaj przykładową grupę" (ten sam format co plik importu).
enum SampleData {
    static let json = """
    {
      "name": "Angielski — podstawy",
      "emoji": "🇬🇧",
      "cards": [
        { "front": "dog", "back": "pies" },
        { "front": "cat", "back": "kot" },
        { "front": "house", "back": "dom" },
        { "front": "water", "back": "woda" },
        { "front": "bread", "back": "chleb" },
        { "front": "friend", "back": "przyjaciel" },
        { "front": "to learn", "back": "uczyć się" },
        { "front": "to remember", "back": "pamiętać" },
        { "front": "beautiful", "back": "piękny" },
        { "front": "tomorrow", "back": "jutro" },
        { "front": "yesterday", "back": "wczoraj" },
        { "front": "always", "back": "zawsze" }
      ]
    }
    """
}
