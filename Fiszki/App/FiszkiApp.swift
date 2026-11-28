import SwiftUI
import SwiftData

@main
struct FiszkiApp: App {
    var body: some Scene {
        WindowGroup {
            DeckListView()
                .fontDesign(.rounded)
                .tint(Theme.accent)
        }
        .modelContainer(for: [Deck.self, Card.self])
    }
}
