import SwiftUI

/// Streak grupy: płomień i liczba dni. Płomień ma kolor, gdy dzień jest już zaliczony.
struct StreakBadge: View {
    let count: Int
    let active: Bool

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.footnote)
                .foregroundStyle(active ? Theme.flame : Theme.textMuted)
            Text("\(count)")
                .font(.subheadline.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(Theme.textPrimary)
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

/// Zakładka przekładki w kolorze grupy, wystająca nad górną krawędź karty.
struct DeckTab: View {
    let colorIndex: Int

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 3, topTrailingRadius: 3, style: .continuous)
            .fill(Theme.deckColor(colorIndex))
            .frame(width: 32, height: 6)
            .accessibilityHidden(true)
    }
}

/// Emoji grupy na spokojnym, podniesionym kwadracie.
struct DeckMark: View {
    let emoji: String
    var size: CGFloat = 44

    var body: some View {
        Text(emoji)
            .font(.system(size: size * 0.55))
            .frame(width: size, height: size)
            .background(Theme.raised, in: RoundedRectangle(cornerRadius: size >= 48 ? 12 : 10, style: .continuous))
            .accessibilityHidden(true)
    }
}

/// Papierowa fiszka: kremowy karton, czerwona linia nagłówka i niebieskie linie.
struct PaperCard: View {
    var cornerRadius: CGFloat = Theme.panelRadius
    var headerHeight: CGFloat = 56
    var lineSpacing: CGFloat = 32

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        shape
            .fill(Theme.paper)
            .overlay {
                Canvas { context, size in
                    var rule = Path()
                    rule.move(to: CGPoint(x: 0, y: headerHeight))
                    rule.addLine(to: CGPoint(x: size.width, y: headerHeight))
                    context.stroke(rule, with: .color(Theme.paperRule), lineWidth: 1)

                    var lines = Path()
                    var y = headerHeight + lineSpacing
                    while y < size.height - lineSpacing / 2 {
                        lines.move(to: CGPoint(x: 0, y: y))
                        lines.addLine(to: CGPoint(x: size.width, y: y))
                        y += lineSpacing
                    }
                    context.stroke(lines, with: .color(Theme.paperLine), lineWidth: 0.75)
                }
                .clipShape(shape)
            }
            .overlay {
                shape.strokeBorder(Color.primary.opacity(scheme == .dark ? 0.08 : 0.06))
            }
            .shadow(color: .black.opacity(scheme == .dark ? 0.35 : 0.05), radius: 1, y: 1)
            .shadow(color: .black.opacity(scheme == .dark ? 0.4 : 0.08), radius: 24, y: 12)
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

    /// Zakładka grupy nad lewym górnym rogiem karty.
    func deckTab(_ colorIndex: Int, inset: CGFloat = 16) -> some View {
        overlay(alignment: .topLeading) {
            DeckTab(colorIndex: colorIndex)
                .offset(x: inset, y: -6)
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
