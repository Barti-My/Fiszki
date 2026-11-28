import SwiftUI
import SwiftData

struct DeckEditorView: View {
    let deck: Deck?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    @State private var name: String
    @State private var emoji: String
    @State private var colorIndex: Int
    @State private var newPerDay: Int
    @State private var newUnlimited: Bool

    init(deck: Deck?) {
        self.deck = deck
        _name = State(initialValue: deck?.name ?? "")
        _emoji = State(initialValue: deck?.emoji ?? "📚")
        _colorIndex = State(initialValue: deck?.colorIndex ?? Int.random(in: 0..<Theme.deckPaletteCount))
        _newPerDay = State(initialValue: deck?.newPerDay ?? 20)
        _newUnlimited = State(initialValue: deck?.newUnlimited ?? false)
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    preview
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets())
                }

                Section("Nazwa") {
                    TextField("np. Angielski B2", text: $name)
                        .font(.headline)
                        .accessibilityIdentifier("deckNameField")
                }

                Section("Ikona") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 10) {
                        ForEach(Theme.emojiOptions, id: \.self) { option in
                            Button {
                                emoji = option
                            } label: {
                                Text(option)
                                    .font(.title2)
                                    .frame(width: 38, height: 38)
                                    .background(
                                        emoji == option ? Theme.accent.opacity(0.25) : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                    TextField("Albo wpisz własne emoji", text: $emoji)
                        .onChange(of: emoji) { _, value in
                            if value.count > 1 { emoji = String(value.suffix(1)) }
                        }
                }

                Section("Kolor") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 8), spacing: 10) {
                        ForEach(0..<Theme.deckPaletteCount, id: \.self) { index in
                            Button {
                                withAnimation(.spring(response: 0.3)) { colorIndex = index }
                            } label: {
                                Circle()
                                    .fill(Theme.gradient(index))
                                    .frame(width: 32, height: 32)
                                    .overlay {
                                        if colorIndex == index {
                                            Image(systemName: "checkmark")
                                                .font(.caption.weight(.heavy))
                                                .foregroundStyle(.white)
                                        }
                                    }
                                    .scaleEffect(colorIndex == index ? 1.12 : 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section {
                    Toggle("Bez limitu nowych", isOn: $newUnlimited)
                        .accessibilityIdentifier("unlimitedNewToggle")
                    Stepper("Nowe fiszki dziennie: \(newPerDay)", value: $newPerDay, in: 0...200, step: 5)
                        .disabled(newUnlimited)
                } footer: {
                    Text(newUnlimited
                         ? "Wszystkie nowe fiszki są dostępne od razu. Powtórki nie mają limitu."
                         : "Tyle nowych fiszek trafia codziennie do nauki. Powtórki nie mają limitu.")
                }
            }
            .scrollContentBackground(.hidden)
            .background(AppBackground())
            .navigationTitle(deck == nil ? "Nowa grupa" : "Edytuj grupę")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Anuluj") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Zapisz", action: save)
                        .fontWeight(.bold)
                        .accessibilityIdentifier("saveDeckButton")
                        .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private var preview: some View {
        HStack(spacing: 14) {
            Text(emoji.isEmpty ? "📚" : emoji)
                .font(.system(size: 30))
                .frame(width: 54, height: 54)
                .background(.white.opacity(0.2), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            Text(trimmedName.isEmpty ? "Nazwa grupy" : trimmedName)
                .font(.title3.weight(.bold))
                .lineLimit(1)
            Spacer()
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(Theme.gradient(colorIndex), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private func save() {
        let finalEmoji = emoji.isEmpty ? "📚" : emoji
        if let deck {
            deck.name = trimmedName
            deck.emoji = finalEmoji
            deck.colorIndex = colorIndex
            deck.newPerDay = newPerDay
            deck.newUnlimited = newUnlimited
        } else {
            let newDeck = Deck(name: trimmedName, emoji: finalEmoji, colorIndex: colorIndex, newPerDay: newPerDay)
            newDeck.newUnlimited = newUnlimited
            context.insert(newDeck)
        }
        try? context.save()
        dismiss()
    }
}
