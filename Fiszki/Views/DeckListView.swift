import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DeckListView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Deck.createdAt) private var decks: [Deck]

    @State private var showingNewDeck = false
    @State private var showingSettings = false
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
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Ustawienia")
                    .accessibilityIdentifier("settingsButton")
                }
            }
            .sheet(isPresented: $showingSettings) {
                SettingsView()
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
                VStack(alignment: .leading, spacing: 32) {
                    TodayHeader(decks: decks, now: now)
                    VStack(alignment: .leading, spacing: 16) {
                        Text("Twoje grupy")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(Theme.textPrimary)
                        // Grupy jako karteczki przyklejone obok siebie, na końcu miejsce na nową.
                        LazyVGrid(columns: [GridItem(.flexible(), spacing: 16), GridItem(.flexible(), spacing: 16)], spacing: 20) {
                            ForEach(Array(decks.enumerated()), id: \.element.persistentModelID) { index, deck in
                                NavigationLink(value: deck) {
                                    DeckTile(deck: deck, now: now)
                                }
                                .buttonStyle(PressableStyle())
                                .rotationEffect(Theme.tilt(index))
                                .accessibilityIdentifier("deck-\(deck.name)")
                                .contextMenu {
                                    Button(role: .destructive) {
                                        deckToDelete = deck
                                    } label: {
                                        Label("Usuń grupę", systemImage: "trash")
                                    }
                                }
                            }
                            NewDeckSlot(
                                onCreate: { showingNewDeck = true },
                                onImport: { showingImporter = true }
                            )
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 4)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
        }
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

        VStack(alignment: .leading, spacing: 12) {
            Text(dateLine)
                .font(.subheadline)
                .foregroundStyle(Theme.textSecondary)
            StatStrip(items: [
                .init(title: "Na dziś", value: "\(dueTotal)"),
                .init(title: "Streak", value: PL.days(bestActive)),
                .init(title: "Zaliczone", value: "\(doneToday)/\(decks.count)"),
            ])
        }
    }

    /// Np. „sobota, 28 listopada”.
    private var dateLine: String {
        now.formatted(
            .dateTime.weekday(.wide).day().month(.wide)
                .locale(Locale(identifier: "pl_PL"))
        )
    }
}

// MARK: - Karteczka grupy

struct DeckTile: View {
    let deck: Deck
    let now: Date

    var body: some View {
        let counts = deck.counts(now: now)
        let streak = deck.displayedStreak(now: now)
        let done = deck.isStreakDoneToday(now: now)

        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .center) {
                Text(deck.emoji)
                    .font(.title2)
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                StreakBadge(count: streak, active: done, onNote: true)
            }
            Spacer(minLength: 12)
            Text(deck.name)
                .font(.headline)
                .foregroundStyle(Theme.noteInk)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(subtitle(counts))
                .font(.footnote)
                .foregroundStyle(Theme.noteInkSecondary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
                .padding(.top, 4)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .aspectRatio(1, contentMode: .fit)
        .background(StickyNote(colorIndex: deck.colorIndex))
        .contentShape(Rectangle())
    }

    private func subtitle(_ counts: DeckCounts) -> String {
        if deck.cards.isEmpty { return "Brak fiszek — dodaj pierwsze" }
        if counts.total == 0 { return "Na dziś gotowe · \(PL.cards(deck.cards.count))" }
        var parts: [String] = []
        let due = counts.review + counts.learning
        if due > 0 { parts.append("\(due) do powtórki") }
        if counts.new > 0 { parts.append("\(counts.new) nowe") }
        return parts.joined(separator: " · ")
    }
}

/// Puste miejsce na kolejną karteczkę, tej samej wielkości co karteczka grupy:
/// górna połowa tworzy nową grupę, dolna importuje grupy z pliku JSON.
private struct NewDeckSlot: View {
    let onCreate: () -> Void
    let onImport: () -> Void

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                VStack(spacing: 0) {
                    half("Nowa grupa", systemImage: "plus", action: onCreate)
                        .accessibilityIdentifier("newDeckSlot")
                    Rectangle()
                        .fill(Theme.textMuted.opacity(0.35))
                        .frame(height: 1)
                        .padding(.horizontal, 16)
                        .accessibilityHidden(true)
                    half("Importuj JSON", systemImage: "square.and.arrow.down", action: onImport)
                        .accessibilityLabel("Importuj z pliku JSON")
                        .accessibilityIdentifier("importSlot")
                }
            }
            .background {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(Theme.textMuted.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4]))
            }
    }

    private func half(_ title: String, systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: systemImage)
                    .font(.title3)
                Text(title)
                    .font(.subheadline.weight(.medium))
            }
            .foregroundStyle(Theme.textSecondary)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressableStyle())
    }
}

// MARK: - Pusty stan

private struct EmptyDecksView: View {
    let onCreate: () -> Void
    let onImport: () -> Void
    let onSample: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Dwie karteczki: pytanie i odpowiedź, przyklejone jedna na drugiej.
            ZStack {
                sampleNote(label: "Pytanie", word: "to achieve", colorIndex: 0)
                    .rotationEffect(.degrees(-6))
                    .offset(x: -40, y: -16)
                sampleNote(label: "Odpowiedź", word: "osiągnąć", colorIndex: 1)
                    .rotationEffect(.degrees(4))
                    .offset(x: 40, y: 16)
            }
            .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text("Zacznij naukę")
                    .font(.title.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                Text("Utwórz grupę fiszek albo zaimportuj ją z pliku JSON.")
                    .font(.body)
                    .foregroundStyle(Theme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.top, 48)

            Spacer()

            VStack(spacing: 12) {
                Button(action: onCreate) {
                    Label("Nowa grupa", systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("createDeckButton")
                Button(action: onImport) {
                    Label("Importuj z pliku JSON", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("importButton")
                Button("Dodaj przykładową grupę", action: onSample)
                    .font(.subheadline.weight(.medium))
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("sampleDeckButton")
            }
        }
        .padding(24)
    }

    private func sampleNote(label: String, word: String, colorIndex: Int) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label)
                .font(.caption)
                .foregroundStyle(Theme.noteInkMuted)
            Spacer(minLength: 0)
            Text(word)
                .font(.system(size: 24, design: .serif))
                .foregroundStyle(Theme.noteInk)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(width: 152, height: 152)
        .background(StickyNote(colorIndex: colorIndex, glueHeight: 20))
    }
}
