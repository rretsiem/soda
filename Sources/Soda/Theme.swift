import SwiftUI

enum SodaAppearance: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var systemImage: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum SodaFontStyle: String, CaseIterable, Identifiable {
    case sans
    case serif

    var id: String { rawValue }

    var label: String {
        switch self {
        case .sans: "Sans"
        case .serif: "Serif"
        }
    }

    var design: Font.Design {
        switch self {
        case .sans: .default
        case .serif: .serif
        }
    }
}

struct ThemePalette: Sendable {
    let background: Color
    let codeBackground: Color
    let text: Color
    let secondaryText: Color
    let border: Color
    let accent: Color
}

enum SodaTheme: String, CaseIterable, Identifiable {
    case `default`
    case paper
    case sepia
    case nord
    case solarized
    case gruvbox

    var id: String { rawValue }

    var label: String {
        switch self {
        case .default: "Default"
        case .paper: "Paper"
        case .sepia: "Sepia"
        case .nord: "Nord"
        case .solarized: "Solarized"
        case .gruvbox: "Gruvbox"
        }
    }

    func palette(for scheme: ColorScheme) -> ThemePalette {
        switch (self, scheme) {
        case (.default, _):
            return ThemePalette(
                background: Color(nsColor: .textBackgroundColor),
                codeBackground: Color.primary.opacity(0.05),
                text: Color.primary,
                secondaryText: Color.secondary,
                border: Color.primary.opacity(0.12),
                accent: Color.accentColor
            )

        case (.paper, .light):
            return ThemePalette(
                background: Color(red: 0.99, green: 0.99, blue: 0.98),
                codeBackground: Color.black.opacity(0.04),
                text: Color(red: 0.13, green: 0.14, blue: 0.16),
                secondaryText: Color(red: 0.44, green: 0.46, blue: 0.50),
                border: Color.black.opacity(0.10),
                accent: Color(red: 0.16, green: 0.44, blue: 0.88)
            )
        case (.paper, .dark):
            return ThemePalette(
                background: Color(red: 0.10, green: 0.11, blue: 0.13),
                codeBackground: Color.white.opacity(0.06),
                text: Color(red: 0.90, green: 0.91, blue: 0.93),
                secondaryText: Color(red: 0.57, green: 0.60, blue: 0.66),
                border: Color.white.opacity(0.12),
                accent: Color(red: 0.44, green: 0.69, blue: 0.99)
            )

        case (.sepia, .light):
            return ThemePalette(
                background: Color(red: 0.97, green: 0.94, blue: 0.88),
                codeBackground: Color(red: 0.92, green: 0.88, blue: 0.80),
                text: Color(red: 0.24, green: 0.19, blue: 0.14),
                secondaryText: Color(red: 0.50, green: 0.43, blue: 0.35),
                border: Color(red: 0.78, green: 0.71, blue: 0.60),
                accent: Color(red: 0.67, green: 0.35, blue: 0.15)
            )
        case (.sepia, .dark):
            return ThemePalette(
                background: Color(red: 0.13, green: 0.11, blue: 0.09),
                codeBackground: Color(red: 0.19, green: 0.16, blue: 0.13),
                text: Color(red: 0.91, green: 0.86, blue: 0.78),
                secondaryText: Color(red: 0.65, green: 0.58, blue: 0.49),
                border: Color(red: 0.31, green: 0.26, blue: 0.21),
                accent: Color(red: 0.88, green: 0.58, blue: 0.33)
            )

        case (.nord, .light):
            return ThemePalette(
                background: Color(red: 0.93, green: 0.94, blue: 0.96),
                codeBackground: Color(red: 0.88, green: 0.90, blue: 0.94),
                text: Color(red: 0.18, green: 0.20, blue: 0.25),
                secondaryText: Color(red: 0.36, green: 0.41, blue: 0.49),
                border: Color(red: 0.80, green: 0.84, blue: 0.89),
                accent: Color(red: 0.37, green: 0.51, blue: 0.67)
            )
        case (.nord, .dark):
            return ThemePalette(
                background: Color(red: 0.18, green: 0.20, blue: 0.25),
                codeBackground: Color(red: 0.23, green: 0.26, blue: 0.32),
                text: Color(red: 0.90, green: 0.91, blue: 0.94),
                secondaryText: Color(red: 0.65, green: 0.70, blue: 0.77),
                border: Color(red: 0.30, green: 0.34, blue: 0.42),
                accent: Color(red: 0.53, green: 0.75, blue: 0.82)
            )

        case (.solarized, .light):
            return ThemePalette(
                background: Color(red: 0.99, green: 0.96, blue: 0.89),
                codeBackground: Color(red: 0.93, green: 0.91, blue: 0.84),
                text: Color(red: 0.35, green: 0.43, blue: 0.46),
                secondaryText: Color(red: 0.51, green: 0.58, blue: 0.59),
                border: Color(red: 0.83, green: 0.81, blue: 0.74),
                accent: Color(red: 0.15, green: 0.55, blue: 0.82)
            )
        case (.solarized, .dark):
            return ThemePalette(
                background: Color(red: 0.00, green: 0.17, blue: 0.21),
                codeBackground: Color(red: 0.03, green: 0.21, blue: 0.26),
                text: Color(red: 0.58, green: 0.63, blue: 0.63),
                secondaryText: Color(red: 0.40, green: 0.48, blue: 0.51),
                border: Color(red: 0.09, green: 0.28, blue: 0.33),
                accent: Color(red: 0.16, green: 0.63, blue: 0.60)
            )

        case (.gruvbox, .light):
            return ThemePalette(
                background: Color(red: 0.98, green: 0.95, blue: 0.78),
                codeBackground: Color(red: 0.92, green: 0.86, blue: 0.70),
                text: Color(red: 0.24, green: 0.22, blue: 0.21),
                secondaryText: Color(red: 0.49, green: 0.44, blue: 0.39),
                border: Color(red: 0.84, green: 0.77, blue: 0.63),
                accent: Color(red: 0.69, green: 0.38, blue: 0.02)
            )
        case (.gruvbox, .dark):
            return ThemePalette(
                background: Color(red: 0.16, green: 0.16, blue: 0.16),
                codeBackground: Color(red: 0.24, green: 0.22, blue: 0.21),
                text: Color(red: 0.92, green: 0.86, blue: 0.70),
                secondaryText: Color(red: 0.66, green: 0.60, blue: 0.52),
                border: Color(red: 0.31, green: 0.29, blue: 0.27),
                accent: Color(red: 0.98, green: 0.74, blue: 0.18)
            )

        @unknown default:
            return ThemePalette(
                background: Color(nsColor: .textBackgroundColor),
                codeBackground: Color.primary.opacity(0.05),
                text: Color.primary,
                secondaryText: Color.secondary,
                border: Color.primary.opacity(0.12),
                accent: Color.accentColor
            )
        }
    }
}
