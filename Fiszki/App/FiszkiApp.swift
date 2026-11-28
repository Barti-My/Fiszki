import SwiftUI
import SwiftData

@main
struct FiszkiApp: App {
    private let container: ModelContainer = {
        // Testy UI startują z pustą bazą w pamięci.
        let inMemory = LaunchOptions.isUITesting
        let configuration = ModelConfiguration(isStoredInMemoryOnly: inMemory)
        do {
            return try ModelContainer(for: Deck.self, Card.self, configurations: configuration)
        } catch {
            fatalError("Nie udało się otworzyć bazy danych: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            DeckListView()
                .fontDesign(.rounded)
                .tint(Theme.accent)
                .preferredColorScheme(LaunchOptions.forcedColorScheme)
        }
        .modelContainer(container)
    }
}

/// Argumenty startowe używane przez testy UI.
enum LaunchOptions {
    static var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("-ui-testing")
    }

    static var forcedColorScheme: ColorScheme? {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-ui-dark") { return .dark }
        if args.contains("-ui-light") { return .light }
        return nil
    }
}
