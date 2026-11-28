import SwiftUI
import UIKit

/// Wygląd aplikacji: kartoteka z papierowymi fiszkami.
/// Spokojne, lekko ciepłe szarości; kolor niosą tylko fiszka, zakładki grup i oceny.
enum Theme {
    // MARK: Neutralna rampa

    static let background = Color(light: 0xF6F5F2, dark: 0x141413)
    static let surface = Color(light: 0xFFFFFF, dark: 0x1C1B1A)
    static let raised = Color(light: 0xEFEEEA, dark: 0x262523)
    static let hairline = Color.primary.opacity(0.08)

    static let textPrimary = Color(light: 0x1C1B19, dark: 0xEDEBE7)
    static let textSecondary = Color(light: 0x57544F, dark: 0xA6A29B)
    static let textMuted = Color(light: 0x77736C, dark: 0x8A867F)

    /// Atramentowy granat — główna akcja w pasku, zaznaczenie, postęp.
    static let accent = Color(light: 0x2B55C8, dark: 0x7FA2F0)

    // MARK: Papierowa fiszka

    static let paper = Color(light: 0xFBF8F1, dark: 0x22201D)
    static let paperRule = Color(light: 0xD9675E, dark: 0xB4574F).opacity(0.55)
    static let paperLine = Color(light: 0x7C9CCB, dark: 0x7C9CCB).opacity(0.22)

    /// Płomień streaka, gdy dzień jest zaliczony.
    static let flame = Color(light: 0xE0622A, dark: 0xF07A3E)

    // MARK: Zakładki grup

    /// Kolory zakładek przekładek — po jednym na grupę.
    static let deckPalette: [Color] = [
        Color(light: 0x4F6BB0, dark: 0x7189C9), // granat
        Color(light: 0xC8553D, dark: 0xD9705A), // cegła
        Color(light: 0x3E8E7E, dark: 0x5AAA99), // morska zieleń
        Color(light: 0xB5487A, dark: 0xCB6B96), // malina
        Color(light: 0x5E8C3A, dark: 0x7CA858), // mech
        Color(light: 0xC98A1E, dark: 0xDCA244), // ochra
        Color(light: 0x3D8DB5, dark: 0x5EA8CC), // błękit
        Color(light: 0x7A5BA6, dark: 0x9479BE), // śliwka
    ]

    static var deckPaletteCount: Int { deckPalette.count }

    static func deckColor(_ index: Int) -> Color {
        let n = deckPalette.count
        return deckPalette[((index % n) + n) % n]
    }

    // MARK: Promienie

    static let controlRadius: CGFloat = 12
    static let cardRadius: CGFloat = 16
    static let panelRadius: CGFloat = 20

    static let emojiOptions = ["📚", "🇬🇧", "🇩🇪", "🇪🇸", "🇫🇷", "🇮🇹", "🇯🇵", "🧠", "💼", "🧪", "🎵", "🌍", "💻", "🩺", "🏛️", "⭐️"]
}

extension Rating {
    var color: Color {
        switch self {
        case .again: return Color(light: 0xC8453B, dark: 0xE5615A)
        case .hard: return Color(light: 0xC98A1E, dark: 0xE0A23F)
        case .good: return Color(light: 0x3E8E5E, dark: 0x5DB37E)
        case .easy: return Color(light: 0x2F7896, dark: 0x5FA9C6)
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

    /// Kolor zależny od trybu jasnego/ciemnego.
    init(light: UInt32, dark: UInt32) {
        self.init(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}

extension Animation {
    /// Jedna krzywa ruchu w całej aplikacji.
    static func app(_ duration: Double = 0.2) -> Animation {
        .timingCurve(0.22, 1, 0.36, 1, duration: duration)
    }
}

/// Tło aplikacji: jedna spokojna powierzchnia.
struct AppBackground: View {
    var body: some View {
        Theme.background.ignoresSafeArea()
    }
}

// MARK: - Style przycisków

/// Główna akcja: grafit z jasnym tekstem (w trybie ciemnym odwrotnie).
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.background)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.textPrimary, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
            .opacity(isEnabled ? (configuration.isPressed ? 0.88 : 1) : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.app(0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                configuration.isPressed ? Theme.raised : Theme.surface,
                in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous)
                    .strokeBorder(Theme.hairline)
            }
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.app(0.15), value: configuration.isPressed)
    }
}

struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .opacity(configuration.isPressed ? 0.9 : 1)
            .animation(.app(0.15), value: configuration.isPressed)
    }
}
