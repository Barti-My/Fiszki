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
                    colorIndex: deck.colorIndex,
                    onDone: close
                )
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else if let card = session.current {
                studyContent(card)
                    .transition(.opacity)
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: session.finished)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.8), trigger: session.reviewed)
        .sensoryFeedback(.selection, trigger: session.showAnswer)
    }

    // MARK: - Nauka

    private func studyContent(_ card: Card) -> some View {
        VStack(spacing: 18) {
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
                insertion: .move(edge: .trailing).combined(with: .opacity),
                removal: .move(edge: .leading).combined(with: .opacity)
            ))
            .onTapGesture { reveal() }
            .accessibilityIdentifier("flashcard")

            Spacer(minLength: 0)

            controls
                .frame(height: 78)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }

    private func topBar(_ card: Card) -> some View {
        VStack(spacing: 12) {
            HStack {
                Button(action: close) {
                    Image(systemName: "xmark")
                        .font(.headline.weight(.bold))
                        .frame(width: 40, height: 40)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(PressableStyle())
                .accessibilityLabel("Zakończ")
                .accessibilityIdentifier("closeStudyButton")

                Spacer()

                VStack(spacing: 2) {
                    Text("\(deck.emoji) \(deck.name)")
                        .font(.subheadline.weight(.bold))
                        .lineLimit(1)
                    Text(session.isExtra ? "Ćwiczenie dodatkowe" : session.isMoreNew ? "Więcej nowych słów" : card.phase.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text("\(session.remaining)")
                    .font(.headline.weight(.heavy))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(session.remaining)))
                    .frame(minWidth: 40, minHeight: 40)
                    .background(.ultraThinMaterial, in: Capsule())
                    .accessibilityLabel("Pozostało: \(session.remaining)")
                    .accessibilityIdentifier("remainingCounter")
            }

            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.primary.opacity(0.08))
                    Capsule()
                        .fill(Theme.gradient(deck.colorIndex))
                        .frame(width: max(8, proxy.size.width * session.progress))
                }
            }
            .frame(height: 8)
            .animation(.spring(response: 0.5, dampingFraction: 0.8), value: session.progress)
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private var controls: some View {
        if session.showAnswer {
            let labels = session.intervalLabels()
            HStack(spacing: 10) {
                ForEach(Rating.allCases) { rating in
                    RatingButton(rating: rating, interval: labels[rating] ?? "") {
                        rate(rating)
                    }
                }
            }
            .transition(.move(edge: .bottom).combined(with: .opacity))
        } else {
            Button(action: reveal) {
                Label("Pokaż odpowiedź", systemImage: "eye.fill")
            }
            .buttonStyle(PrimaryButtonStyle(colorIndex: deck.colorIndex))
            .accessibilityIdentifier("revealButton")
            .transition(.opacity)
        }
    }

    private func reveal() {
        guard !session.showAnswer else { return }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) {
            session.reveal()
        }
    }

    private func rate(_ rating: Rating) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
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
            CardFace(label: "PYTANIE", text: front, secondary: nil, colorIndex: colorIndex, hint: "Dotknij, aby odwrócić")
                .rotation3DEffect(.degrees(frontAngle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            CardFace(label: "ODPOWIEDŹ", text: back, secondary: front, colorIndex: colorIndex, hint: nil)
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

private struct CardFace: View {
    let label: String
    let text: String
    let secondary: String?
    let colorIndex: Int
    let hint: String?

    var body: some View {
        VStack(spacing: 16) {
            Text(label)
                .font(.caption.weight(.heavy))
                .tracking(2.5)
                .foregroundStyle(Theme.gradient(colorIndex))

            Spacer(minLength: 0)

            if let secondary {
                Text(secondary)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                Capsule()
                    .fill(Theme.gradient(colorIndex))
                    .frame(width: 44, height: 4)
            }

            Text(text)
                .font(.system(size: 36, weight: .bold, design: .rounded))
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.35)

            Spacer(minLength: 0)

            if let hint {
                Label(hint, systemImage: "hand.tap.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 320, maxHeight: 460)
        .background {
            RoundedRectangle(cornerRadius: 34, style: .continuous)
                .fill(.ultraThinMaterial)
                .overlay {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .fill(Theme.gradient(colorIndex).opacity(0.08))
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 34, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
                }
        }
        .shadow(color: Theme.colors(colorIndex)[0].opacity(0.25), radius: 28, y: 14)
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
                    .font(.caption.weight(.bold))
                    .opacity(0.9)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(rating.title)
                    .font(.subheadline.weight(.heavy))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(rating.color.gradient, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: rating.color.opacity(0.35), radius: 10, y: 5)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel("\(rating.title), następnie za \(interval)")
        .accessibilityIdentifier("rate-\(rating.key)")
    }
}
