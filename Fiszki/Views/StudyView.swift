import SwiftUI
import SwiftData

struct StudyView: View {
    let deck: Deck

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var session: StudySession
    /// Kierunek przejścia fiszek: przy cofaniu wjeżdżają z lewej.
    @State private var goingBack = false

    init(deck: Deck, extra: Bool, moreNew: Bool = false) {
        self.deck = deck
        _session = State(initialValue: StudySession(deck: deck, extra: extra, moreNew: moreNew))
    }

    var body: some View {
        ZStack {
            AppBackground()
            if session.finished {
                SessionSummaryView(
                    reviewed: session.reviewed,
                    cardsStudied: session.cardsStudied,
                    ratingCounts: session.ratingCounts,
                    streakBefore: session.streakBefore,
                    streakAfter: session.streakAfter,
                    dayCompleted: session.dayCompleted,
                    colorIndex: deck.colorIndex,
                    onDone: close,
                    onUndo: session.canUndo ? undo : nil
                )
                .transition(.opacity.combined(with: .offset(y: 8)))
            } else if let card = session.current {
                studyContent(card)
                    .transition(.opacity)
            }
        }
        .animation(.app(0.4), value: session.finished)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.8), trigger: session.reviewed)
        .sensoryFeedback(.selection, trigger: session.showAnswer)
    }

    // MARK: - Nauka

    private func studyContent(_ card: Card) -> some View {
        VStack(spacing: 16) {
            topBar(card)

            Spacer(minLength: 0)

            FlipCard(
                front: session.question,
                back: session.answer,
                revealed: session.showAnswer,
                colorIndex: session.colorIndex
            )
            .id(card.persistentModelID)
            .transition(.asymmetric(
                insertion: .offset(x: goingBack ? -32 : 32).combined(with: .opacity),
                removal: .offset(x: goingBack ? 32 : -32).combined(with: .opacity)
            ))
            .onTapGesture { reveal() }
            .accessibilityIdentifier("flashcard")
            .rotationEffect(.degrees(-1))

            Spacer(minLength: 0)

            controls
                .frame(height: 72)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    private func topBar(_ card: Card) -> some View {
        VStack(spacing: 12) {
            HStack {
                CircleButton(systemImage: "xmark", action: close)
                    .accessibilityLabel("Zakończ")
                    .accessibilityIdentifier("closeStudyButton")

                Spacer()

                VStack(spacing: 2) {
                    Text("\(deck.emoji) \(deck.name)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(session.isExtra ? "Ćwiczenie dodatkowe" : session.isMoreNew ? "Więcej nowych słów" : card.phase.title)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                }

                Spacer()

                // Cofa ostatnią ocenę — fiszka wraca z odpowiedzią do ponownej oceny.
                CircleButton(systemImage: "arrow.uturn.backward", action: undo)
                    .disabled(!session.canUndo)
                    .opacity(session.canUndo ? 1 : 0.35)
                    .animation(.app(), value: session.canUndo)
                    .accessibilityLabel("Cofnij ostatnią ocenę")
                    .accessibilityIdentifier("undoButton")
            }

            HStack(spacing: 12) {
                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Theme.hairline)
                        Capsule()
                            .fill(Theme.accent)
                            .frame(width: max(4, proxy.size.width * session.progress))
                    }
                }
                .frame(height: 4)
                .animation(.app(0.4), value: session.progress)

                Text("\(session.remaining)")
                    .font(.footnote.weight(.medium).monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
                    .contentTransition(.numericText(value: Double(session.remaining)))
                    .frame(minWidth: 24, alignment: .trailing)
                    .accessibilityLabel("Pozostało: \(session.remaining)")
                    .accessibilityIdentifier("remainingCounter")
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var controls: some View {
        if session.showAnswer {
            let labels = session.intervalLabels()
            HStack(spacing: 8) {
                ForEach(Rating.allCases) { rating in
                    RatingButton(rating: rating, interval: labels[rating] ?? "") {
                        rate(rating)
                    }
                }
            }
            .transition(.opacity.combined(with: .offset(y: 8)))
        } else {
            Button(action: reveal) {
                Text("Pokaż odpowiedź")
            }
            .buttonStyle(PrimaryButtonStyle())
            .accessibilityIdentifier("revealButton")
            .transition(.opacity)
        }
    }

    private func reveal() {
        guard !session.showAnswer else { return }
        withAnimation(.app(0.3)) {
            session.reveal()
        }
    }

    private func rate(_ rating: Rating) {
        move(back: false) { session.rate(rating) }
    }

    private func undo() {
        guard session.canUndo else { return }
        move(back: true) { session.undo() }
    }

    /// Zmienia fiszkę z przejściem w odpowiednią stronę. Gdy kierunek się zmienia,
    /// najpierw ustawiamy go na bieżącej fiszce, a samą zmianę robimy w następnym kroku —
    /// inaczej znikająca fiszka odjechałaby w starą stronę.
    private func move(back: Bool, _ change: @escaping () -> Void) {
        let apply = {
            withAnimation(.app(0.35)) { change() }
            try? context.save()
        }
        if goingBack == back {
            apply()
        } else {
            goingBack = back
            DispatchQueue.main.async(execute: apply)
        }
    }

    private func close() {
        try? context.save()
        dismiss()
    }
}

// MARK: - Karta z animacją obrotu

struct FlipCard: View {
    let front: String
    let back: String
    let revealed: Bool
    let colorIndex: Int

    @State private var frontAngle: Double = 0
    @State private var backAngle: Double = 90

    var body: some View {
        ZStack {
            CardFace(label: "Pytanie", text: front, secondary: nil, colorIndex: colorIndex, hint: "Dotknij, aby odwrócić")
                .rotation3DEffect(.degrees(frontAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            CardFace(label: "Odpowiedź", text: back, secondary: front, colorIndex: colorIndex, hint: nil)
                .rotation3DEffect(.degrees(backAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
        }
        .onAppear { apply(revealed, animated: false) }
        .onChange(of: revealed) { _, newValue in
            apply(newValue, animated: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(revealed ? "\(front): \(back)" : front)
        .accessibilityAddTraits(.isButton)
    }

    private func apply(_ isRevealed: Bool, animated: Bool) {
        guard animated else {
            frontAngle = isRevealed ? -90 : 0
            backAngle = isRevealed ? 0 : 90
            return
        }
        if isRevealed {
            withAnimation(.easeIn(duration: 0.16)) { frontAngle = -90 }
            withAnimation(.easeOut(duration: 0.24).delay(0.16)) { backAngle = 0 }
        } else {
            withAnimation(.easeIn(duration: 0.16)) { backAngle = 90 }
            withAnimation(.easeOut(duration: 0.24).delay(0.16)) { frontAngle = 0 }
        }
    }
}

/// Jedna strona fiszki: kwadratowa karteczka w kolorze grupy, etykieta na pasku kleju, słowo pośrodku.
private struct CardFace: View {
    let label: String
    let text: String
    let secondary: String?
    let colorIndex: Int
    let hint: String?

    var body: some View {
        VStack(spacing: 0) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(Theme.noteInkMuted)
                .frame(maxWidth: .infinity, minHeight: 40, alignment: .leading)

            Spacer(minLength: 12)

            VStack(spacing: 12) {
                if let secondary {
                    Text(secondary)
                        .font(.system(.title3, design: .serif))
                        .foregroundStyle(Theme.noteInkSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
                Text(text)
                    .font(.system(size: 40, weight: .regular, design: .serif))
                    .foregroundStyle(Theme.noteInk)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.35)
            }

            Spacer(minLength: 12)

            Group {
                if let hint {
                    Label(hint, systemImage: "hand.tap")
                        .font(.footnote)
                        .foregroundStyle(Theme.noteInkMuted)
                } else {
                    Color.clear
                }
            }
            .frame(height: 24)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 20)
        .frame(maxWidth: 420)
        .aspectRatio(1, contentMode: .fit)
        .background(StickyNote(colorIndex: colorIndex, glueHeight: 40))
    }
}

// MARK: - Przycisk oceny

private struct RatingButton: View {
    let rating: Rating
    let interval: String
    let action: () -> Void

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(interval)
                    .font(.footnote.monospacedDigit())
                    .foregroundStyle(Theme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(rating.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                rating.color.opacity(scheme == .dark ? 0.22 : 0.16),
                in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(rating.title), następnie za \(interval)")
        .accessibilityIdentifier("rate-\(rating.key)")
    }
}

// MARK: - Okrągły przycisk paska

private struct CircleButton: View {
    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.medium))
                .foregroundStyle(Theme.textPrimary)
                .frame(width: 40, height: 40)
                .background(Theme.surface, in: Circle())
                .overlay { Circle().strokeBorder(Theme.hairline) }
        }
        .buttonStyle(PressableStyle())
    }
}
