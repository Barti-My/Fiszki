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
                                    .frame(maxWidth: .infinity, minHeight: 36)
                                    .background(
                                        emoji == option ? Theme.raised : Color.clear,
                                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    )
                                    .overlay {
                                        if emoji == option {
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(Theme.accent, lineWidth: 1.5)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(emoji == option ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 4)
                    TextField("Albo wpisz własne emoji", text: $emoji)
                        .onChange(of: emoji) { _, value in
                            if value.count > 1 { emoji = String(value.suffix(1)) }
                        }
                }

                Section("Kolor") {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 8), spacing: 8) {
                        ForEach(0..<Theme.deckPaletteCount, id: \.self) { index in
                            Button {
                                withAnimation(.app(0.15)) { colorIndex = index }
                            } label: {
                                // Mała karteczka w danym kolorze, wybrana ma obwódkę.
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Theme.deckColor(index))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(0.08))
                                    }
                                    .frame(width: 24, height: 24)
                                    .padding(4)
                                    .overlay {
                                        if colorIndex == index {
                                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                                .strokeBorder(Theme.textPrimary, lineWidth: 2)
                                        }
                                    }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Kolor \(index + 1)")
                            .accessibilityAddTraits(colorIndex == index ? .isSelected : [])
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
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("saveDeckButton")
                        .disabled(trimmedName.isEmpty)
                }
            }
        }
    }

    private var preview: some View {
        HStack(spacing: 12) {
            Text(emoji.isEmpty ? "📚" : emoji)
                .font(.title2)
            Text(trimmedName.isEmpty ? "Nazwa grupy" : trimmedName)
                .font(.headline)
                .foregroundStyle(trimmedName.isEmpty ? Theme.noteInkMuted : Theme.noteInk)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
        .padding(.bottom, 16)
        .background(StickyNote(colorIndex: colorIndex, glueHeight: 20))
        .rotationEffect(.degrees(-0.8))
        .padding(.vertical, 8)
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
