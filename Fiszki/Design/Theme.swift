import SwiftUI
import UIKit

/// Wygląd aplikacji: karteczki samoprzylepne na spokojnym tle.
/// Interfejs w lekko ciepłych szarościach; kolor niosą karteczki grup, fiszka i oceny.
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

    /// Tekst na głównym przycisku w kolorze akcentu.
    static let onAccent = Color(light: 0xFFFFFF, dark: 0x141413)

    // MARK: Karteczki samoprzylepne

    /// Kolory karteczek — po jednym na grupę. W trybie ciemnym przygaszone, tekst zawsze ciemny.
    static let deckPalette: [Color] = [
        Color(light: 0xFFE58A, dark: 0xD6C063), // żółta
        Color(light: 0xFFC2D4, dark: 0xD59AAC), // różowa
        Color(light: 0xC9EBB1, dark: 0xA3C48C), // zielona
        Color(light: 0xBCDDF5, dark: 0x94B5CD), // błękitna
        Color(light: 0xFFD0A1, dark: 0xD6A97C), // pomarańczowa
        Color(light: 0xD9C8F3, dark: 0xB1A1CB), // liliowa
        Color(light: 0xB9E8D9, dark: 0x93C1B2), // miętowa
        Color(light: 0xFFC2B3, dark: 0xD69B8D), // koralowa
    ]

    static var deckPaletteCount: Int { deckPalette.count }

    static func deckColor(_ index: Int) -> Color {
        let n = deckPalette.count
        return deckPalette[((index % n) + n) % n]
    }

    /// Atrament na karteczce — ciemny w obu trybach, bo karteczka zawsze jest jasna.
    static let noteInk = Color(hex: 0x23211D)
    static let noteInkSecondary = Color(hex: 0x23211D, opacity: 0.72)
    static let noteInkMuted = Color(hex: 0x23211D, opacity: 0.56)

    /// Lekki przechył karteczki, jakby przyklejonej ręką. Stały dla danej pozycji.
    static func tilt(_ index: Int) -> Angle {
        let tilts: [Double] = [-1.4, 1.0, 0.6, -0.8, 1.3, -0.5]
        return .degrees(tilts[((index % tilts.count) + tilts.count) % tilts.count])
    }

    /// Płomień streaka, gdy dzień jest zaliczony.
    static let flame = Color(light: 0xE0622A, dark: 0xF07A3E)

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

/// Główna akcja: atramentowy granat.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.onAccent)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Theme.accent, in: RoundedRectangle(cornerRadius: Theme.controlRadius, style: .continuous))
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
