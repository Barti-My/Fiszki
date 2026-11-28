import SwiftUI

enum Theme {
    static let accent = Color(hex: 0x7F5AF0)

    /// Pary kolorów gradientów grup.
    static let deckPalette: [[Color]] = [
        [Color(hex: 0x7F5AF0), Color(hex: 0x2CB1FF)],
        [Color(hex: 0xFF6B6B), Color(hex: 0xFFB347)],
        [Color(hex: 0x00C9A7), Color(hex: 0x4D8BFF)],
        [Color(hex: 0xF857A6), Color(hex: 0xFF5858)],
        [Color(hex: 0x11998E), Color(hex: 0x38EF7D)],
        [Color(hex: 0xFA709A), Color(hex: 0xF6A13A)],
        [Color(hex: 0x4FACFE), Color(hex: 0x00C6FB)],
        [Color(hex: 0x667EEA), Color(hex: 0x764BA2)],
    ]

    static var deckPaletteCount: Int { deckPalette.count }

    static func colors(_ index: Int) -> [Color] {
        let n = deckPalette.count
        return deckPalette[((index % n) + n) % n]
    }

    static func gradient(_ index: Int) -> LinearGradient {
        LinearGradient(colors: colors(index), startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static let flame = LinearGradient(
        colors: [Color(hex: 0xFFD166), Color(hex: 0xFF7A00), Color(hex: 0xFF3D3D)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let emojiOptions = ["📚", "🇬🇧", "🇩🇪", "🇪🇸", "🇫🇷", "🇮🇹", "🇯🇵", "🧠", "💼", "🧪", "🎵", "🌍", "💻", "🩺", "🏛️", "⭐️"]
}

extension Rating {
    var color: Color {
        switch self {
        case .again: return Color(hex: 0xFF4D6D)
        case .hard: return Color(hex: 0xFF9F1C)
        case .good: return Color(hex: 0x2EC4B6)
        case .easy: return Color(hex: 0x4D96FF)
        }
    }

    var symbol: String {
        switch self {
        case .again: return "arrow.counterclockwise"
        case .hard: return "tortoise.fill"
        case .good: return "checkmark"
        case .easy: return "bolt.fill"
        }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Tło aplikacji: ciemne/jasne z miękkimi, rozmytymi plamami koloru.
struct AppBackground: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        ZStack {
            (scheme == .dark ? Color(hex: 0x0B0B14) : Color(hex: 0xF3F3F9))
            Circle()
                .fill(Color(hex: 0x7F5AF0).opacity(scheme == .dark ? 0.35 : 0.18))
                .frame(width: 420, height: 420)
                .blur(radius: 120)
                .offset(x: -150, y: -320)
            Circle()
                .fill(Color(hex: 0x2CB1FF).opacity(scheme == .dark ? 0.25 : 0.14))
                .frame(width: 380, height: 380)
                .blur(radius: 120)
                .offset(x: 170, y: 320)
        }
        .ignoresSafeArea()
    }
}

// MARK: - Style przycisków

struct PrimaryButtonStyle: ButtonStyle {
    var colorIndex: Int = 0

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(Theme.gradient(colorIndex), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .shadow(color: Theme.colors(colorIndex)[0].opacity(0.4), radius: 14, y: 6)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08))
            }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.3, dampingFraction: 0.7), value: configuration.isPressed)
    }
}
