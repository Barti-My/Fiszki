import SwiftUI

struct SessionSummaryView: View {
    let reviewed: Int
    let cardsStudied: Int
    let ratingCounts: [Rating: Int]
    let streakBefore: Int
    let streakAfter: Int
    let dayCompleted: Bool
    let colorIndex: Int
    let onDone: () -> Void
    /// Cofnięcie ostatniej oceny (wraca do nauki) — `nil`, gdy nie ma czego cofać.
    let onUndo: (() -> Void)?

    @State private var shownStreak: Int
    @State private var streakTick = 0

    init(reviewed: Int, cardsStudied: Int, ratingCounts: [Rating: Int], streakBefore: Int, streakAfter: Int, dayCompleted: Bool, colorIndex: Int, onDone: @escaping () -> Void, onUndo: (() -> Void)? = nil) {
        self.reviewed = reviewed
        self.cardsStudied = cardsStudied
        self.ratingCounts = ratingCounts
        self.streakBefore = streakBefore
        self.streakAfter = streakAfter
        self.dayCompleted = dayCompleted
        self.colorIndex = colorIndex
        self.onDone = onDone
        self.onUndo = onUndo
        _shownStreak = State(initialValue: streakBefore)
    }

    private var streakGrew: Bool { streakAfter > streakBefore }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 16) {
                // Streak zapisany na karteczce w kolorze grupy.
                VStack(spacing: 0) {
                    Image(systemName: "flame.fill")
                        .font(.title3)
                        .foregroundStyle(dayCompleted ? Theme.flame : Theme.noteInkMuted)
                        .frame(maxWidth: .infinity, minHeight: 32, alignment: .leading)
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    Text("\(shownStreak)")
                        .font(.system(size: 80, weight: .regular, design: .serif))
                        .monospacedDigit()
                        .foregroundStyle(Theme.noteInk)
                        .contentTransition(.numericText(value: Double(shownStreak)))
                        .accessibilityIdentifier("summaryStreak")
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .frame(width: 168, height: 168)
                .background(StickyNote(colorIndex: colorIndex, glueHeight: 32))
                .rotationEffect(.degrees(2))
                .padding(.bottom, 8)

                VStack(spacing: 8) {
                    Text(headline)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .multilineTextAlignment(.center)
                        .accessibilityIdentifier("summaryHeadline")
                    Text(subheadline)
                        .font(.subheadline)
                        .foregroundStyle(Theme.textSecondary)
                        .multilineTextAlignment(.center)
                }
            }

            if reviewed > 0 {
                RatingBreakdown(counts: ratingCounts)
                    .padding(.top, 40)
            }

            Spacer()

            VStack(spacing: 8) {
                Button(action: onDone) {
                    Text("Gotowe")
                }
                .buttonStyle(PrimaryButtonStyle())
                .accessibilityIdentifier("doneButton")

                if let onUndo {
                    Button(action: onUndo) {
                        Label("Cofnij ostatnią ocenę", systemImage: "arrow.uturn.backward")
                            .font(.subheadline.weight(.medium))
                            .frame(minHeight: 44)
                    }
                    .tint(Theme.textSecondary)
                    .accessibilityIdentifier("summaryUndoButton")
                }
            }
        }
        .padding(24)
        .sensoryFeedback(.success, trigger: streakTick)
        .onAppear {
            guard streakAfter != streakBefore else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                withAnimation(.app(0.4)) {
                    shownStreak = streakAfter
                }
                streakTick += 1
            }
        }
    }

    private var headline: String {
        if reviewed == 0 { return "Brak fiszek do nauki" }
        if streakGrew { return "Streak rośnie: \(PL.days(streakAfter)) z rzędu" }
        if streakAfter > 0 { return "Sesja zakończona · Streak: \(PL.days(streakAfter))" }
        return "Sesja zakończona"
    }

    private var subheadline: String {
        if reviewed == 0 { return "Wróć później, gdy fiszki będą do powtórki" }
        var base = "Przerobiono \(PL.cards(cardsStudied))"
        if reviewed > cardsStudied {
            base += " (\(reviewed) " + PL.plural(reviewed, one: "odpowiedź", few: "odpowiedzi", many: "odpowiedzi") + ")"
        }
        base += "."
        if dayCompleted {
            return base + " Wróć jutro, żeby nie przerwać serii."
        }
        return base + " Dokończ zaległe fiszki, żeby zaliczyć dzień."
    }
}

/// Podział odpowiedzi na oceny: jeden pasek i liczby pod nim.
private struct RatingBreakdown: View {
    let counts: [Rating: Int]

    private var total: Int {
        Rating.allCases.reduce(0) { $0 + counts[$1, default: 0] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Odpowiedzi")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Theme.textPrimary)

            GeometryReader { proxy in
                let used = Rating.allCases.filter { counts[$0, default: 0] > 0 }
                let gaps = CGFloat(max(used.count - 1, 0)) * 2
                HStack(spacing: 2) {
                    ForEach(used) { rating in
                        Rectangle()
                            .fill(rating.color)
                            .frame(width: (proxy.size.width - gaps) * CGFloat(counts[rating, default: 0]) / CGFloat(max(total, 1)))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .frame(height: 12)
            .accessibilityHidden(true)

            HStack(spacing: 0) {
                ForEach(Rating.allCases) { rating in
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(counts[rating, default: 0])")
                            .font(.title3.weight(.medium))
                            .monospacedDigit()
                            .foregroundStyle(Theme.textPrimary)
                        HStack(spacing: 6) {
                            Circle()
                                .fill(rating.color)
                                .frame(width: 6, height: 6)
                            Text(rating.title)
                                .font(.footnote)
                                .foregroundStyle(Theme.textSecondary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityElement(children: .combine)
                }
            }
        }
        .padding(20)
        .cardSurface(radius: Theme.panelRadius)
    }
}
