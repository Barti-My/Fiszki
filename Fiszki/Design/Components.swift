import SwiftUI

/// Płomień ze streakiem. Zapalony, gdy dzień jest już zaliczony.
struct StreakBadge: View {
    let count: Int
    let active: Bool
    var onDark = true

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "flame.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(active ? AnyShapeStyle(Theme.flame) : AnyShapeStyle(inactiveColor))
            Text("\(count)")
                .font(.subheadline.weight(.heavy))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(count)))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(onDark ? AnyShapeStyle(Color.black.opacity(0.22)) : AnyShapeStyle(Material.ultraThinMaterial), in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Streak: \(PL.days(count))" + (active ? ", dziś zaliczony" : ""))
    }

    private var inactiveColor: Color {
        onDark ? .white.opacity(0.55) : .secondary
    }
}

/// Mały kafelek ze statystyką.
struct StatTile: View {
    let title: String
    let value: String
    let icon: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.15), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(value)
                .font(.title2.weight(.heavy))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
                .minimumScaleFactor(0.85)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06))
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
