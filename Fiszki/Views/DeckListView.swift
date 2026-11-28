import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DeckListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Deck.createdAt) private var decks: [Deck]

    @State private var showingNewDeck = false
    @State private var showingImporter = false
    @State private var alert: AppAlert?
    @State private var deckToDelete: Deck?

    var body: some View {
        NavigationStack {
            ZStack {
                AppBackground()
                TimelineView(.periodic(from: .now, by: 60)) { timeline in
                    content(now: timeline.date)
                }
            }
            .navigationTitle("Fiszki")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { addMenu }
            }
            .navigationDestination(for: Deck.self) { deck in
                DeckDetailView(deck: deck)
            }
            .sheet(isPresented: $showingNewDeck) {
                DeckEditorView(deck: nil)
            }
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [.json],
                allowsMultipleSelection: true
            ) { result in
                handleImport(result)
            }
            .appAlert($alert)
            .confirmationDialog(
                "Usunąć grupę?",
                isPresented: Binding(
                    get: { deckToDelete != nil },
                    set: { if !$0 { deckToDelete = nil } }
                ),
                titleVisibility: .visible,
                presenting: deckToDelete
            ) { deck in
                Button("Usuń „\(deck.name)”", role: .destructive) {
                    withAnimation {
                        context.delete(deck)
                        try? context.save()
                    }
                }
            } message: { deck in
                Text("Usuniesz \(PL.cards(deck.cards.count)) razem z postępem i streakiem. Tego nie da się cofnąć.")
            }
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        if decks.isEmpty {
            EmptyDecksView(
                onCreate: { showingNewDeck = true },
                onImport: { showingImporter = true },
                onSample: addSampleDeck
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    TodayHeader(decks: decks, now: now)
                    Text("Twoje grupy")
                        .font(.title3.weight(.bold))
                        .padding(.top, 4)
                    LazyVStack(spacing: 14) {
                        ForEach(decks) { deck in
                            NavigationLink(value: deck) {
                                DeckTile(deck: deck, now: now)
                            }
                            .buttonStyle(PressableStyle())
                            .accessibilityIdentifier("deck-\(deck.name)")
                            .contextMenu {
                                Button(role: .destructive) {
                                    deckToDelete = deck
                                } label: {
                                    Label("Usuń grupę", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var addMenu: some View {
        Menu {
            Button {
                showingNewDeck = true
            } label: {
                Label("Nowa grupa", systemImage: "plus.rectangle.on.rectangle")
            }
            Button {
                showingImporter = true
            } label: {
                Label("Importuj z pliku JSON", systemImage: "square.and.arrow.down")
            }
        } label: {
            Image(systemName: "plus")
                .font(.headline.weight(.bold))
                .frame(width: 36, height: 36)
                .background(.ultraThinMaterial, in: Circle())
        }
        .accessibilityLabel("Dodaj")
        .accessibilityIdentifier("addMenu")
    }

    private func handleImport(_ result: Result<[URL], Error>) {
        switch result {
        case .failure(let error):
            alert = AppAlert(title: "Nie udało się otworzyć pliku", message: error.localizedDescription)
        case .success(let urls):
            do {
                var files: [DeckFile] = []
                for url in urls {
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    let data = try Data(contentsOf: url)
                    let name = url.deletingPathExtension().lastPathComponent
                    files += try DeckFileCodec.decode(data, fallbackName: name)
                }
                let summary = try DeckImporter.importDecks(files, into: context)
                alert = AppAlert(title: "Zaimportowano", message: summary.message)
            } catch {
                alert = AppAlert(title: "Błąd importu", message: error.localizedDescription)
            }
        }
    }

    private func addSampleDeck() {
        do {
            let files = try DeckFileCodec.decode(Data(SampleData.json.utf8))
            try DeckImporter.importDecks(files, into: context)
        } catch {
            alert = AppAlert(title: "Błąd", message: error.localizedDescription)
        }
    }
}

// MARK: - Nagłówek „dziś"

private struct TodayHeader: View {
    let decks: [Deck]
    let now: Date

    var body: some View {
        let dueTotal = decks.reduce(0) { $0 + $1.counts(now: now).total }
        let bestActive = decks.map { $0.displayedStreak(now: now) }.max() ?? 0
        let doneToday = decks.filter { $0.isStreakDoneToday(now: now) }.count

        VStack(alignment: .leading, spacing: 14) {
            Text(greeting)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 12) {
                StatTile(title: "Fiszki na dziś", value: "\(dueTotal)", icon: "rectangle.stack.fill", tint: Theme.accent)
                StatTile(title: "Najdłuższy streak", value: PL.days(bestActive), icon: "flame.fill", tint: .orange)
                StatTile(title: "Zaliczone dziś", value: "\(doneToday)/\(decks.count)", icon: "checkmark.seal.fill", tint: .green)
            }
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: now)
        switch hour {
        case 5..<12: return "Dzień dobry! Czas na poranną powtórkę ☀️"
        case 12..<18: return "Cześć! Kilka minut nauki? 📖"
        default: return "Dobry wieczór! Domknij dzisiejsze streaki 🌙"
        }
    }
}

// MARK: - Kafelek grupy

struct DeckTile: View {
    let deck: Deck
    let now: Date

    var body: some View {
        let counts = deck.counts(now: now)
        let streak = deck.displayedStreak(now: now)
        let done = deck.isStreakDoneToday(now: now)

        HStack(spacing: 16) {
            Text(deck.emoji)
                .font(.system(size: 32))
                .frame(width: 58, height: 58)
                .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 18, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text(deck.name)
                    .font(.title3.weight(.bold))
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
                Text(subtitle(counts))
                    .font(.subheadline.weight(.medium))
                    .opacity(0.85)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 8)
            StreakBadge(count: streak, active: done)
        }
        .foregroundStyle(.white)
        .padding(18)
        .background {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Theme.gradient(deck.colorIndex))
                .overlay(alignment: .topTrailing) {
                    Circle()
                        .fill(.white.opacity(0.12))
                        .frame(width: 140, height: 140)
                        .offset(x: 40, y: -60)
                }
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        }
        .shadow(color: Theme.colors(deck.colorIndex)[0].opacity(0.35), radius: 16, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
    }

    private func subtitle(_ counts: DeckCounts) -> String {
        if deck.cards.isEmpty { return "Brak fiszek — dodaj pierwsze" }
        if counts.total == 0 { return "Na dziś gotowe ✓ · \(PL.cards(deck.cards.count))" }
        var parts: [String] = []
        let due = counts.review + counts.learning
        if due > 0 { parts.append("\(due) do powtórki") }
        if counts.new > 0 { parts.append("\(counts.new) nowe") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - Pusty stan

private struct EmptyDecksView: View {
    let onCreate: () -> Void
    let onImport: () -> Void
    let onSample: () -> Void

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Theme.gradient(7))
                    .frame(width: 110, height: 140)
                    .rotationEffect(.degrees(-10))
                    .offset(x: -18)
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(Theme.gradient(0))
                    .frame(width: 110, height: 140)
                    .rotationEffect(.degrees(8))
                    .offset(x: 18)
                    .overlay {
                        Image(systemName: "sparkles")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundStyle(.white)
                            .rotationEffect(.degrees(8))
                            .offset(x: 18)
                    }
            }
            .shadow(color: Theme.accent.opacity(0.4), radius: 24, y: 12)
            .padding(.bottom, 10)

            VStack(spacing: 8) {
                Text("Zacznij naukę")
                    .font(.largeTitle.weight(.heavy))
                Text("Utwórz grupę fiszek albo zaimportuj ją z pliku JSON.")
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            Spacer()
            VStack(spacing: 12) {
                Button(action: onCreate) {
                    Label("Nowa grupa", systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle(colorIndex: 0))
                .accessibilityIdentifier("createDeckButton")
                Button(action: onImport) {
                    Label("Importuj z pliku JSON", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("importButton")
                Button("Dodaj przykładową grupę", action: onSample)
                    .font(.subheadline.weight(.semibold))
                    .padding(.top, 4)
                    .accessibilityIdentifier("sampleDeckButton")
            }
        }
        .padding(24)
    }
}
