import SwiftUI

/// Streak grupy: płomień i liczba dni. Płomień ma kolor, gdy dzień jest już zaliczony.
struct StreakBadge: View {
    let count: Int
    let active: Bool
    /// Na karteczce tekst jest atramentem, nie kolorem interfejsu.
    var onNote = false

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.footnote)
                .foregroundStyle(active ? Theme.flame : (onNote ? Theme.noteInkMuted : Theme.textMuted))
            Text("\(count)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(onNote ? Theme.noteInk : Theme.textPrimary)
                .contentTransition(.numericText(value: Double(count)))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Streak: \(PL.days(count))" + (active ? ", dziś zaliczony" : ""))
    }
}

/// Pasek kilku liczb w jednej karcie, rozdzielonych cienkimi liniami.
struct StatStrip: View {
    struct Item {
        let title: String
        let value: String
    }

    let items: [Item]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.value)
                        .font(.title2.weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    Text(item.title)
                        .font(.footnote)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2, reservesSpace: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .overlay(alignment: .leading) {
                    if index > 0 {
                        Rectangle()
                            .fill(Theme.hairline)
                            .frame(width: 1)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 16)
        .cardSurface()
    }
}

/// Karteczka samoprzylepna w kolorze grupy: pasek kleju u góry,
/// dół lekko odstaje od tła, więc cień jest mocniejszy niż przy krawędzi z klejem.
struct StickyNote: View {
    let colorIndex: Int
    var glueHeight: CGFloat = 24

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 4, style: .continuous)
        shape
            .fill(Theme.deckColor(colorIndex))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.black.opacity(0.045))
                    .frame(height: glueHeight)
            }
            .overlay(alignment: .bottom) {
                LinearGradient(colors: [.clear, .black.opacity(0.05)], startPoint: .top, endPoint: .bottom)
                    .frame(height: 48)
            }
            .clipShape(shape)
            .shadow(color: .black.opacity(scheme == .dark ? 0.4 : 0.08), radius: 1, y: 1)
            .shadow(color: .black.opacity(scheme == .dark ? 0.45 : 0.12), radius: 10, y: 6)
    }
}

extension View {
    /// Karta na powierzchni aplikacji z cienką linią brzegu.
    func cardSurface(radius: CGFloat = Theme.cardRadius) -> some View {
        background(Theme.surface, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Theme.hairline)
            }
    }
}

/// Komunikat w alercie.
struct AppAlert: Identifiable {
    let id = UUID()
    let title: String
    let message: String
}

extension View {
    func appAlert(_ alert: Binding<AppAlert?>) -> some View {
        self.alert(
            alert.wrappedValue?.title ?? "",
            isPresented: Binding(
                get: { alert.wrappedValue != nil },
                set: { if !$0 { alert.wrappedValue = nil } }
            ),
            presenting: alert.wrappedValue
        ) { _ in
            Button("OK", role: .cancel) {}
        } message: { item in
            Text(item.message)
        }
    }
}
