import SwiftUI
import SwiftData

struct CardEditorView: View {
    let deck: Deck
    let card: Card?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var front: String
    @State private var back: String
    @State private var addedCount = 0
    @State private var confirmReset = false
    @FocusState private var focus: Field?

    private enum Field { case front, back }

    init(deck: Deck, card: Card?) {
        self.deck = deck
        self.card = card
        _front = State(initialValue: card?.front ?? "")
        _back = State(initialValue: card?.back ?? "")
    }

    private var isValid: Bool {
        !front.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !back.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Przód — pytanie") {
                    TextField("np. dog", text: $front, axis: .vertical)
                        .font(.title3.weight(.semibold))
                        .lineLimit(1...6)
                        .focused($focus, equals: .front)
                        .accessibilityIdentifier("cardFrontField")
                        .submitLabel(.next)
                }
                Section("Tył — odpowiedź") {
                    TextField("np. pies", text: $back, axis: .vertical)
                        .font(.title3)
                        .lineLimit(1...6)
                        .focused($focus, equals: .back)
                        .accessibilityIdentifier("cardBackField")
                }

                if card == nil {
                    Section {
                        Button {
                            saveNew()
                            front = ""
                            back = ""
                            focus = .front
                        } label: {
                            Label("Zapisz i dodaj kolejną", systemImage: "plus.circle.fill")
                        }
                        .disabled(!isValid)
                        .accessibilityIdentifier("saveAndNextButton")
                    } footer: {
                        if addedCount > 0 {
                            Text("Dodano: \(PL.cards(addedCount))")
                        }
                    }
                }

                if let card {
                    Section("Postęp") {
                        LabeledContent("Etap", value: card.phase.title)
                        LabeledContent("Powtórki", value: "\(card.reps)")
                        LabeledContent("Pomyłki", value: "\(card.lapses)")
                        LabeledContent("Łatwość", value: card.ease.formatted(.number.precision(.fractionLength(2))))
                        LabeledContent("Następna powtórka", value: nextReviewText(card))
                        Button("Resetuj postęp fiszki", role: .destructive) {
                            confirmReset = true
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle(card == nil ? "Nowa fiszka" : "Edytuj fiszkę")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(card == nil && addedCount > 0 ? "Gotowe" : "Anuluj") { dismiss() }
                        .accessibilityIdentifier("cancelCardButton")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz") {
                        if card == nil { saveNew() } else { saveExisting() }
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(!isValid)
                    .accessibilityIdentifier("saveCardButton")
                }
            }
            .confirmationDialog("Zresetować postęp?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Resetuj", role: .destructive) {
                    card?.resetProgress()
                    try? context.save()
                }
            } message: {
                Text("Fiszka wróci do stanu „nowa”.")
            }
            .onAppear {
                if card == nil { focus = .front }
            }
        }
    }

    private func nextReviewText(_ card: Card) -> String {
        if card.phase == .new { return "po pierwszej nauce" }
        let now = Date()
        if card.due <= now { return "teraz" }
        return "za " + IntervalFormatter.short(seconds: card.due.timeIntervalSince(now))
    }

    private func saveNew() {
        guard isValid else { return }
        let newCard = Card(
            front: front.trimmingCharacters(in: .whitespacesAndNewlines),
            back: back.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        context.insert(newCard)
        deck.cards.append(newCard)
        try? context.save()
        addedCount += 1
    }

    private func saveExisting() {
        guard let card, isValid else { return }
        card.front = front.trimmingCharacters(in: .whitespacesAndNewlines)
        card.back = back.trimmingCharacters(in: .whitespacesAndNewlines)
        try? context.save()
    }
}
