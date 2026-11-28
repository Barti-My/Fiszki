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
                Section {
                    header(now: timeline.date)
                }
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
                .listRowSeparator(.hidden)

                Section {
                    if filteredCards.isEmpty {
                        Text(search.isEmpty ? "Brak fiszek. Dodaj pierwszą przyciskiem +." : "Nic nie znaleziono.")
                            .foregroundStyle(.secondary)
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
                }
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

    @ViewBuilder
    private func header(now: Date) -> some View {
        let counts = deck.counts(now: now)
        let streak = deck.displayedStreak(now: now)
        let doneToday = deck.isStreakDoneToday(now: now)

        VStack(spacing: 14) {
            VStack(spacing: 10) {
                Text(deck.emoji)
                    .font(.system(size: 54))
                Text(deck.name)
                    .font(.title.weight(.heavy))
                    .multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    StreakBadge(count: streak, active: doneToday)
                        .accessibilityIdentifier("streakBadge")
                    Text("Rekord: \(PL.days(deck.bestStreak))")
                        .font(.subheadline.weight(.semibold))
                        .opacity(0.85)
                }
                Text(doneToday ? "Dzisiejszy dzień zaliczony 🔥" : streakHint(counts: counts, streak: streak))
                    .font(.footnote.weight(.medium))
                    .opacity(0.85)
                    .multilineTextAlignment(.center)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 26)
            .padding(.horizontal, 16)
            .background {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(Theme.gradient(deck.colorIndex))
                    .overlay(alignment: .bottomLeading) {
                        Circle().fill(.white.opacity(0.1)).frame(width: 180, height: 180).offset(x: -60, y: 70)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
            }
            .shadow(color: Theme.colors(deck.colorIndex)[0].opacity(0.35), radius: 18, y: 8)

            HStack(spacing: 10) {
                StatTile(title: "Nowe", value: "\(counts.new)", icon: "sparkles", tint: Rating.easy.color)
                StatTile(title: "W nauce", value: "\(counts.learning)", icon: "brain.head.profile", tint: Rating.hard.color)
                StatTile(title: "Powtórki", value: "\(counts.review)", icon: "arrow.triangle.2.circlepath", tint: Rating.good.color)
            }

            if !deck.cards.isEmpty {
                directionPicker
            }

            studyButton(counts: counts)
        }
        .padding(.vertical, 8)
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
        VStack(alignment: .leading, spacing: 8) {
            Label("Kierunek nauki", systemImage: "arrow.left.arrow.right")
                .font(.subheadline.weight(.bold))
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
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            Label("Kolejność", systemImage: "shuffle")
                .font(.subheadline.weight(.bold))
                .padding(.top, 4)
            Picker("Kolejność", selection: shuffledBinding) {
                Text("Po kolei").tag(false)
                Text("Wymieszane").tag(true)
            }
            .pickerStyle(.segmented)
            .accessibilityIdentifier("orderPicker")
            Text(deck.shuffled
                 ? "Nowe słowa losowane z całej grupy, powtórki przemieszane z nowymi."
                 : "Nowe słowa w kolejności z pliku.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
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
            return "Raz „\(card.front)” → „\(card.back)”, raz odwrotnie — losowo przy każdej fiszce."
        }
    }

    @ViewBuilder
    private func studyButton(counts: DeckCounts) -> some View {
        if deck.cards.isEmpty {
            VStack(spacing: 8) {
                Button {
                    addingCard = true
                } label: {
                    Label("Dodaj pierwsze fiszki", systemImage: "plus")
                }
                .buttonStyle(PrimaryButtonStyle(colorIndex: deck.colorIndex))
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
            .buttonStyle(PrimaryButtonStyle(colorIndex: deck.colorIndex))
            .accessibilityIdentifier("studyButton")
        } else {
            VStack(spacing: 8) {
                Text("Na dziś wszystko zrobione 🎉")
                    .font(.headline)
                    .accessibilityIdentifier("allDoneText")
                let newLeft = deck.newCardsSorted.count
                if newLeft > 0 {
                    Button {
                        studyMode = .moreNew
                    } label: {
                        Label(
                            "Więcej nowych słów · \(min(newLeft, StudyDefaults.moreNewSessionSize))",
                            systemImage: deck.shuffled ? "shuffle" : "sparkles"
                        )
                    }
                    .buttonStyle(PrimaryButtonStyle(colorIndex: deck.colorIndex))
                    .accessibilityIdentifier("moreNewButton")
                    Text("Nowe słowa w grupie: \(newLeft). Streak już zaliczony — to nauka ponad limit.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Button {
                    studyMode = .extra
                } label: {
                    Label("Ćwicz dodatkowo", systemImage: "dumbbell.fill")
                }
                .buttonStyle(SecondaryButtonStyle())
                .accessibilityIdentifier("extraStudyButton")
            }
        }
    }

    private func streakHint(counts: DeckCounts, streak: Int) -> String {
        if counts.total > 0 {
            return streak > 0
                ? "Przerób zaległe fiszki, żeby utrzymać streak."
                : "Przerób zaległe fiszki, żeby zacząć streak."
        }
        return "Nic nie zalega — „Ćwicz dodatkowo” zalicza dzień."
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
            Image(systemName: "ellipsis.circle")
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

private struct CardRow: View {
    let card: Card
    let now: Date

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(card.front)
                    .font(.body.weight(.semibold))
                    .lineLimit(2)
                Text(card.back)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
            Spacer(minLength: 8)
            Text(dueText)
                .font(.caption.weight(.bold))
                .foregroundStyle(tint)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(tint.opacity(0.14), in: Capsule())
        }
        .contentShape(Rectangle())
    }

    private var dueText: String {
        if card.phase == .new { return "nowa" }
        return IntervalFormatter.until(card.due, now: now)
    }

    private var tint: Color {
        switch card.phase {
        case .new: return Rating.easy.color
        case .learning, .relearning: return Rating.hard.color
        case .review: return card.due <= now ? Rating.again.color : Rating.good.color
        }
    }
}
