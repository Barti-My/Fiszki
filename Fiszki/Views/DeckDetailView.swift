import SwiftUI
import SwiftData
import UniformTypeIdentifiers

struct DeckDetailView: View {
    let deck: Deck

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var studyMode: StudyMode?
    @State private var editingCard: Card?
    @State private var addingCard = false
    @State private var editingDeck = false
    @State private var confirmDelete = false
    @State private var search = ""
    @State private var showingImporter = false
    @State private var alert: AppAlert?

    enum StudyMode: Identifiable {
        case normal, extra, moreNew
        var id: Self { self }
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            List {
                // Każdy element nagłówka w osobnym wierszu: przełączniki i przycisk nauki
                // w jednym wierszu listy zabierały sobie dotknięcia.
                Section {
                    let now = timeline.date
                    let counts = deck.counts(now: now)
                    deckNote(now: now, counts: counts)
                        .headerRow(top: 12, bottom: 12)
                    StatStrip(items: [
                        .init(title: "Nowe", value: "\(counts.new)"),
                        .init(title: "W nauce", value: "\(counts.learning)"),
                        .init(title: "Powtórki", value: "\(counts.review)"),
                    ])
                    .headerRow()
                    if !deck.cards.isEmpty {
                        directionPicker
                            .headerRow()
                    }
                    studyButton(counts: counts)
                        .headerRow(bottom: 8)
                }

                Section {
                    if filteredCards.isEmpty {
                        Text(search.isEmpty ? "Brak fiszek. Dodaj pierwszą przyciskiem +" : "Nic nie znaleziono")
                            .foregroundStyle(Theme.textSecondary)
                    }
                    ForEach(filteredCards) { card in
                        Button {
                            editingCard = card
                        } label: {
                            CardRow(card: card, now: timeline.date)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("cardRow")
                    }
                    .onDelete(perform: deleteCards)
                } header: {
                    Text("Fiszki · \(deck.cards.count)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Theme.textSecondary)
                        .textCase(nil)
                }
                .listRowBackground(Theme.surface)
            }
        }
        .scrollContentBackground(.hidden)
        .background(AppBackground())
        .searchable(text: $search, prompt: "Szukaj fiszek")
        .navigationTitle(deck.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    addingCard = true
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityLabel("Dodaj fiszkę")
                .accessibilityIdentifier("addCardButton")
                menu
            }
        }
        .fullScreenCover(item: $studyMode) { mode in
            StudyView(deck: deck, extra: mode == .extra, moreNew: mode == .moreNew)
        }
        .sheet(item: $editingCard) { card in
            CardEditorView(deck: deck, card: card)
        }
        .sheet(isPresented: $addingCard) {
            CardEditorView(deck: deck, card: nil)
        }
        .sheet(isPresented: $editingDeck) {
            DeckEditorView(deck: deck)
        }
        .fileImporter(
            isPresented: $showingImporter,
            allowedContentTypes: [.json],
            allowsMultipleSelection: true
        ) { result in
            handleImport(result)
        }
        .appAlert($alert)
        .confirmationDialog("Usunąć grupę „\(deck.name)”?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Usuń grupę", role: .destructive, action: deleteDeck)
        } message: {
            Text("Usuniesz \(PL.cards(deck.cards.count)) razem z postępem i streakiem.")
        }
    }

    // MARK: - Nagłówek

    /// Karteczka grupy: emoji, nazwa, streak i podpowiedź, co zrobić dziś.
    private func deckNote(now: Date, counts: DeckCounts) -> some View {
        let streak = deck.displayedStreak(now: now)
        let doneToday = deck.isStreakDoneToday(now: now)

        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                Text(deck.emoji)
                    .font(.title)
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                StreakBadge(count: streak, active: doneToday, onNote: true)
                    .accessibilityIdentifier("streakBadge")
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(deck.name)
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(Theme.noteInk)
                    .lineLimit(3)
                Text("Rekord: \(PL.days(deck.bestStreak))")
                    .font(.subheadline)
                    .foregroundStyle(Theme.noteInkSecondary)
            }
            Text(doneToday ? "Dzisiejszy dzień zaliczony" : streakHint(counts: counts, streak: streak))
                .font(.footnote)
                .foregroundStyle(Theme.noteInkSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(StickyNote(colorIndex: deck.colorIndex, glueHeight: 32))
        .rotationEffect(.degrees(-0.6))
    }

    private var directionBinding: Binding<StudyDirection> {
        Binding(
            get: { deck.direction },
            set: { newValue in
                deck.direction = newValue
                try? context.save()
            }
        )
    }

    private var shuffledBinding: Binding<Bool> {
        Binding(
            get: { deck.shuffled },
            set: { newValue in
                deck.shuffled = newValue
                try? context.save()
            }
        )
    }

    private var directionPicker: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Kierunek nauki")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                Picker("Kierunek nauki", selection: directionBinding) {
                    ForEach(StudyDirection.allCases) { direction in
                        Text(direction.title)
                            .tag(direction)
                            .accessibilityIdentifier("direction-\(direction.key)")
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("directionPicker")
                Text(directionHint)
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Kolejność")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                Picker("Kolejność", selection: shuffledBinding) {
                    Text("Po kolei").tag(false)
                    Text("Wymieszane").tag(true)
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("orderPicker")
                Text(deck.shuffled
                     ? "Nowe słowa losowane z całej grupy, powtórki przemieszane z nowymi"
                     : "Nowe słowa w kolejności z pliku")
                    .font(.footnote)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .cardSurface()
    }

    /// Opis kierunku na przykładzie pierwszej fiszki, np. „to achieve” → „osiągnąć”.
    private var directionHint: String {
        guard let card = deck.cards.min(by: { $0.createdAt < $1.createdAt }) else { return "" }
        switch deck.direction {
        case .forward:
            return "Pytanie: „\(card.front)” → odpowiedź: „\(card.back)”"
        case .reverse:
            return "Pytanie: „\(card.back)” → odpowiedź: „\(card.front)”"
        case .mixed:
            return "Raz „\(card.front)” → „\(card.back)”, raz odwrotnie — losowo przy każdej fiszce"
        }
    }

    @ViewBuilder
    private func studyButton(counts: DeckCounts) -> some View {
        if deck.cards.isEmpty {
            VStack(spacing: 12) {
                Button {
                    addingCard = true
                } label: {
                    Label("Dodaj pierwsze fiszki", systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("addFirstCardButton")
                Button {
                    showingImporter = true
                } label: {
                    Label("Dodaj z pliku JSON", systemImage: "square.and.arrow.down")
                }
                .buttonStyle(SecondaryButtonStyle())
            }
        } else if counts.total > 0 {
            Button {
                studyMode = .normal
            } label: {
                Label("Ucz się · \(counts.total)", systemImage: "play.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("studyButton")
        } else {
            VStack(spacing: 12) {
                Text("Na dziś wszystko zrobione")
                    .font(.headline)
                    .foregroundStyle(Theme.textPrimary)
                    .accessibilityIdentifier("allDoneText")
                let newLeft = deck.newCardsSorted.count
                if newLeft > 0 {
                    Button {
                        studyMode = .moreNew
                    } label: {
                        Label(
                            "Więcej nowych słów · \(min(newLeft, StudyDefaults.moreNewSessionSize))",
                            systemImage: deck.shuffled ? "shuffle" : "plus"
                        )
                    }
                    .buttonStyle(PrimaryButtonStyle())
                    .accessibilityIdentifier("moreNewButton")
                    Text("Nowe słowa w grupie: \(newLeft). Streak już zaliczony — to nauka ponad limit.")
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                Button {
                    studyMode = .extra
                } label: {
                    Label("Ćwicz dodatkowo", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("extraStudyButton")
            }
        }
    }

    private func streakHint(counts: DeckCounts, streak: Int) -> String {
        if counts.total > 0 {
            return streak > 0
                ? "Przerób zaległe fiszki, żeby utrzymać streak"
                : "Przerób zaległe fiszki, żeby zacząć streak"
        }
        return "Nic nie zalega — „Ćwicz dodatkowo” zalicza dzień"
    }

    private var menu: some View {
        Menu {
            Button {
                editingDeck = true
            } label: {
                Label("Edytuj grupę", systemImage: "pencil")
            }
            Button {
                showingImporter = true
            } label: {
                Label("Dodaj fiszki z pliku JSON", systemImage: "square.and.arrow.down")
            }
            ShareLink(
                item: DeckExport(file: DeckImporter.export(deck)),
                preview: SharePreview("\(deck.name).json")
            ) {
                Label("Eksportuj do JSON", systemImage: "square.and.arrow.up")
            }
            Divider()
            Button(role: .destructive) {
                confirmDelete = true
            } label: {
                Label("Usuń grupę", systemImage: "trash")
            }
        } label: {
            Image(systemName: "ellipsis")
        }
    }

    // MARK: - Dane

    private var filteredCards: [Card] {
        let sorted = deck.cards.sorted { $0.createdAt < $1.createdAt }
        let query = search.trimmingCharacters(in: .whitespaces)
        guard !query.isEmpty else { return sorted }
        return sorted.filter {
            $0.front.localizedCaseInsensitiveContains(query) || $0.back.localizedCaseInsensitiveContains(query)
        }
    }

    private func deleteCards(at offsets: IndexSet) {
        let cards = filteredCards
        for index in offsets {
            context.delete(cards[index])
        }
        try? context.save()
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
                    files += try DeckFileCodec.decode(data, fallbackName: deck.name)
                }
                let summary = try DeckImporter.importCards(files, into: deck, context: context)
                alert = AppAlert(title: "Dodano do „\(deck.name)”", message: summary.message)
            } catch {
                alert = AppAlert(title: "Błąd importu", message: error.localizedDescription)
            }
        }
    }

    private func deleteDeck() {
        let doomed = self.deck
        let modelContext = self.context
        dismiss()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            modelContext.delete(doomed)
            try? modelContext.save()
        }
    }
}

private extension View {
    /// Wiersz nagłówka grupy: bez tła i linii, z odstępem od sąsiednich wierszy.
    func headerRow(top: CGFloat = 8, bottom: CGFloat = 8) -> some View {
        listRowBackground(Color.clear)
            .listRowInsets(EdgeInsets(top: top, leading: 0, bottom: bottom, trailing: 0))
            .listRowSeparator(.hidden)
    }
}

private struct CardRow: View {
    let card: Card
    let now: Date

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(card.front)
                    .font(.body.weight(.medium))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                Text(card.back)
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 6, height: 6)
                Text(dueText)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
            }
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
    }

    private var dueText: String {
        if card.phase == .new { return "nowa" }
        return IntervalFormatter.until(card.due, now: now)
    }

    /// Kropka stanu: nowa, w nauce, zaległa albo zaplanowana powtórka.
    private var tint: Color {
        switch card.phase {
        case .new: return Theme.textMuted
        case .learning, .relearning: return Rating.hard.color
        case .review: return card.due <= now ? Rating.again.color : Rating.good.color
        }
    }
}
