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

    @State private var shownStreak: Int
    @State private var bounce = 0
    @State private var glow = false

    init(reviewed: Int, cardsStudied: Int, ratingCounts: [Rating: Int], streakBefore: Int, streakAfter: Int, dayCompleted: Bool, colorIndex: Int, onDone: @escaping () -> Void) {
        self.reviewed = reviewed
        self.cardsStudied = cardsStudied
        self.ratingCounts = ratingCounts
        self.streakBefore = streakBefore
        self.streakAfter = streakAfter
        self.dayCompleted = dayCompleted
        self.colorIndex = colorIndex
        self.onDone = onDone
        _shownStreak = State(initialValue: streakBefore)
    }

    private var streakGrew: Bool { streakAfter > streakBefore }

    var body: some View {
        VStack(spacing: 22) {
            Spacer()

            ZStack {
                Circle()
                    .fill(Theme.flame)
                    .frame(width: 200, height: 200)
                    .blur(radius: 60)
                    .opacity(glow ? 0.7 : 0.25)
                Image(systemName: "flame.fill")
                    .font(.system(size: 110, weight: .bold))
                    .foregroundStyle(Theme.flame)
                    .symbolEffect(.bounce, value: bounce)
                    .shadow(color: .orange.opacity(0.5), radius: 20, y: 8)
            }

            VStack(spacing: 6) {
                Text("\(shownStreak)")
                    .font(.system(size: 72, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText(value: Double(shownStreak)))
                    .accessibilityIdentifier("summaryStreak")
                Text(headline)
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("summaryHeadline")
                Text(subheadline)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            if reviewed > 0 {
                HStack(spacing: 10) {
                    ForEach(Rating.allCases) { rating in
                        VStack(spacing: 4) {
                            Text("\(ratingCounts[rating, default: 0])")
                                .font(.title3.weight(.heavy))
                                .foregroundStyle(rating.color)
                            Text(rating.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                }
                .padding(.top, 6)
            }

            Spacer()

            Button(action: onDone) {
                Text("Gotowe")
            }
            .buttonStyle(PrimaryButtonStyle(colorIndex: colorIndex))
            .accessibilityIdentifier("doneButton")
        }
        .padding(24)
        .sensoryFeedback(.success, trigger: bounce)
        .onAppear {
            guard streakAfter != streakBefore else { return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                withAnimation(.spring(response: 0.6, dampingFraction: 0.7)) {
                    shownStreak = streakAfter
                    glow = true
                }
                bounce += 1
            }
        }
    }

    private var headline: String {
        if reviewed == 0 { return "Brak fiszek do nauki" }
        if streakGrew { return "Streak rośnie! \(PL.days(streakAfter)) z rzędu" }
        if streakAfter > 0 { return "Dobra robota! Streak: \(PL.days(streakAfter))" }
        return "Dobra robota!"
    }

    private var subheadline: String {
        if reviewed == 0 { return "Wróć później, gdy fiszki będą do powtórki." }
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
