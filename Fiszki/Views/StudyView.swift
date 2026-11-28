import SwiftUI
import SwiftData

struct StudyView: View {
    let deck: Deck

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var session: StudySession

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
                    onDone: close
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
                colorIndex: deck.colorIndex
            )
            .id(card.persistentModelID)
            .transition(.asymmetric(
                insertion: .offset(x: 32).combined(with: .opacity),
                removal: .offset(x: -32).combined(with: .opacity)
            ))
            .onTapGesture { reveal() }
            .accessibilityIdentifier("flashcard")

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
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.body.weight(.medium))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(Theme.surface, in: Circle())
                        .overlay { Circle().strokeBorder(Theme.hairline) }
                }
                .buttonStyle(PressableStyle())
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

                Text("\(session.remaining)")
                    .font(.subheadline.weight(.medium).monospaced())
                    .foregroundStyle(Theme.textSecondary)
                    .contentTransition(.numericText(value: Double(session.remaining)))
                    .frame(minWidth: 40, minHeight: 40)
                    .accessibilityLabel("Pozostało: \(session.remaining)")
                    .accessibilityIdentifier("remainingCounter")
            }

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
        withAnimation(.app(0.35)) {
            session.rate(rating)
        }
        try? context.save()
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

/// Jedna strona papierowej fiszki: etykieta nad czerwoną linią, słowo pośrodku.
private struct CardFace: View {
    let label: String
    let text: String
    let secondary: String?
    let colorIndex: Int
    let hint: String?

    /// Wysokość pola nad czerwoną linią — taka sama w `PaperCard`.
    private let headerHeight: CGFloat = 56

    var body: some View {
        VStack(spacing: 0) {
            Text(label)
                .font(.footnote)
                .foregroundStyle(Theme.textMuted)
                .frame(maxWidth: .infinity, minHeight: headerHeight, alignment: .leading)

            Spacer(minLength: 16)

            VStack(spacing: 12) {
                if let secondary {
                    Text(secondary)
                        .font(.system(.title3, design: .serif))
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                        .lineLimit(3)
                }
                Text(text)
                    .font(.system(size: 40, weight: .regular, design: .serif))
                    .foregroundStyle(Theme.textPrimary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.35)
            }

            Spacer(minLength: 16)

            Group {
                if let hint {
                    Label(hint, systemImage: "hand.tap")
                        .font(.footnote)
                        .foregroundStyle(Theme.textMuted)
                } else {
                    Color.clear
                }
            }
            .frame(height: 24)
            .padding(.bottom, 20)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 320, maxHeight: 460)
        .background(PaperCard(headerHeight: headerHeight))
        .deckTab(colorIndex, inset: 24)
    }
}

// MARK: - Przycisk oceny

private struct RatingButton: View {
    let rating: Rating
    let interval: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Text(interval)
                    .font(.footnote.monospaced())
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
            .cardSurface(radius: Theme.controlRadius)
            .overlay(alignment: .bottom) {
                Capsule()
                    .fill(rating.color)
                    .frame(width: 24, height: 3)
                    .padding(.bottom, 8)
            }
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(rating.title), następnie za \(interval)")
        .accessibilityIdentifier("rate-\(rating.key)")
    }
}
