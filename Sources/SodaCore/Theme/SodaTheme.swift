import Foundation

public enum SchemeKind: String, CaseIterable, Sendable, Equatable {
    case light
    case dark
}

public enum SodaAppearance: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    public var systemImage: String {
        switch self {
        case .system: "circle.lefthalf.filled"
        case .light: "sun.max"
        case .dark: "moon"
        }
    }

    public var schemeKind: SchemeKind? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

public enum SodaFontStyle: String, CaseIterable, Identifiable, Sendable {
    case sans
    case serif

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .sans: "Sans"
        case .serif: "Serif"
        }
    }
}

public struct ThemePalette: Sendable, Equatable {
    public let background: RGBA
    public let codeBackground: RGBA
    public let text: RGBA
    public let secondaryText: RGBA
    public let border: RGBA
    public let accent: RGBA

    public init(
        background: RGBA,
        codeBackground: RGBA,
        text: RGBA,
        secondaryText: RGBA,
        border: RGBA,
        accent: RGBA
    ) {
        self.background = background
        self.codeBackground = codeBackground
        self.text = text
        self.secondaryText = secondaryText
        self.border = border
        self.accent = accent
    }
}

public enum SodaTheme: String, CaseIterable, Identifiable, Sendable {
    case `default`
    case paper
    case sepia
    case nord
    case solarized
    case gruvbox

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .default: "Default"
        case .paper: "Paper"
        case .sepia: "Sepia"
        case .nord: "Nord"
        case .solarized: "Solarized"
        case .gruvbox: "Gruvbox"
        }
    }

    /// Returns a palette of opaque sRGB values with all alphas composited over `background`.
    public func palette(for scheme: SchemeKind) -> ThemePalette {
        switch (self, scheme) {
        case (.default, .light):
            let bg = RGBA.white
            return ThemePalette(
                background: bg,
                codeBackground: RGBA(r: 0, g: 0, b: 0, a: 0.05).composited(over: bg),
                text: RGBA(r: 0, g: 0, b: 0, a: 0.85).composited(over: bg),
                secondaryText: RGBA(r: 0, g: 0, b: 0, a: 0.50).composited(over: bg),
                border: RGBA(r: 0, g: 0, b: 0, a: 0.12).composited(over: bg),
                accent: RGBA(r: 0.0, g: 0.478, b: 1.0)
            )
        case (.default, .dark):
            let bg = RGBA(hex: 0x1E1E1E)
            return ThemePalette(
                background: bg,
                codeBackground: RGBA(r: 1, g: 1, b: 1, a: 0.05).composited(over: bg),
                text: RGBA(r: 1, g: 1, b: 1, a: 0.85).composited(over: bg),
                secondaryText: RGBA(r: 1, g: 1, b: 1, a: 0.55).composited(over: bg),
                border: RGBA(r: 1, g: 1, b: 1, a: 0.12).composited(over: bg),
                accent: RGBA(r: 0.039, g: 0.518, b: 1.0)
            )

        case (.paper, .light):
            let bg = RGBA(r: 0.99, g: 0.99, b: 0.98)
            return ThemePalette(
                background: bg,
                codeBackground: RGBA(r: 0, g: 0, b: 0, a: 0.04).composited(over: bg),
                text: RGBA(r: 0.13, g: 0.14, b: 0.16),
                secondaryText: RGBA(r: 0.44, g: 0.46, b: 0.50),
                border: RGBA(r: 0, g: 0, b: 0, a: 0.10).composited(over: bg),
                accent: RGBA(r: 0.16, g: 0.44, b: 0.88)
            )
        case (.paper, .dark):
            let bg = RGBA(r: 0.10, g: 0.11, b: 0.13)
            return ThemePalette(
                background: bg,
                codeBackground: RGBA(r: 1, g: 1, b: 1, a: 0.06).composited(over: bg),
                text: RGBA(r: 0.90, g: 0.91, b: 0.93),
                secondaryText: RGBA(r: 0.57, g: 0.60, b: 0.66),
                border: RGBA(r: 1, g: 1, b: 1, a: 0.12).composited(over: bg),
                accent: RGBA(r: 0.44, g: 0.69, b: 0.99)
            )

        case (.sepia, .light):
            return ThemePalette(
                background: RGBA(r: 0.97, g: 0.94, b: 0.88),
                codeBackground: RGBA(r: 0.92, g: 0.88, b: 0.80),
                text: RGBA(r: 0.24, g: 0.19, b: 0.14),
                secondaryText: RGBA(r: 0.50, g: 0.43, b: 0.35),
                border: RGBA(r: 0.78, g: 0.71, b: 0.60),
                accent: RGBA(r: 0.67, g: 0.35, b: 0.15)
            )
        case (.sepia, .dark):
            return ThemePalette(
                background: RGBA(r: 0.13, g: 0.11, b: 0.09),
                codeBackground: RGBA(r: 0.19, g: 0.16, b: 0.13),
                text: RGBA(r: 0.91, g: 0.86, b: 0.78),
                secondaryText: RGBA(r: 0.65, g: 0.58, b: 0.49),
                border: RGBA(r: 0.31, g: 0.26, b: 0.21),
                accent: RGBA(r: 0.88, g: 0.58, b: 0.33)
            )

        case (.nord, .light):
            return ThemePalette(
                background: RGBA(r: 0.93, g: 0.94, b: 0.96),
                codeBackground: RGBA(r: 0.88, g: 0.90, b: 0.94),
                text: RGBA(r: 0.18, g: 0.20, b: 0.25),
                secondaryText: RGBA(r: 0.36, g: 0.41, b: 0.49),
                border: RGBA(r: 0.80, g: 0.84, b: 0.89),
                accent: RGBA(r: 0.37, g: 0.51, b: 0.67)
            )
        case (.nord, .dark):
            return ThemePalette(
                background: RGBA(r: 0.18, g: 0.20, b: 0.25),
                codeBackground: RGBA(r: 0.23, g: 0.26, b: 0.32),
                text: RGBA(r: 0.90, g: 0.91, b: 0.94),
                secondaryText: RGBA(r: 0.65, g: 0.70, b: 0.77),
                border: RGBA(r: 0.30, g: 0.34, b: 0.42),
                accent: RGBA(r: 0.53, g: 0.75, b: 0.82)
            )

        case (.solarized, .light):
            return ThemePalette(
                background: RGBA(r: 0.99, g: 0.96, b: 0.89),
                codeBackground: RGBA(r: 0.93, g: 0.91, b: 0.84),
                text: RGBA(r: 0.35, g: 0.43, b: 0.46),
                secondaryText: RGBA(r: 0.51, g: 0.58, b: 0.59),
                border: RGBA(r: 0.83, g: 0.81, b: 0.74),
                accent: RGBA(r: 0.15, g: 0.55, b: 0.82)
            )
        case (.solarized, .dark):
            return ThemePalette(
                background: RGBA(r: 0.00, g: 0.17, b: 0.21),
                codeBackground: RGBA(r: 0.03, g: 0.21, b: 0.26),
                text: RGBA(r: 0.58, g: 0.63, b: 0.63),
                secondaryText: RGBA(r: 0.40, g: 0.48, b: 0.51),
                border: RGBA(r: 0.09, g: 0.28, b: 0.33),
                accent: RGBA(r: 0.16, g: 0.63, b: 0.60)
            )

        case (.gruvbox, .light):
            return ThemePalette(
                background: RGBA(r: 0.98, g: 0.95, b: 0.78),
                codeBackground: RGBA(r: 0.92, g: 0.86, b: 0.70),
                text: RGBA(r: 0.24, g: 0.22, b: 0.21),
                secondaryText: RGBA(r: 0.49, g: 0.44, b: 0.39),
                border: RGBA(r: 0.84, g: 0.77, b: 0.63),
                accent: RGBA(r: 0.69, g: 0.38, b: 0.02)
            )
        case (.gruvbox, .dark):
            return ThemePalette(
                background: RGBA(r: 0.16, g: 0.16, b: 0.16),
                codeBackground: RGBA(r: 0.24, g: 0.22, b: 0.21),
                text: RGBA(r: 0.92, g: 0.86, b: 0.70),
                secondaryText: RGBA(r: 0.66, g: 0.60, b: 0.52),
                border: RGBA(r: 0.31, g: 0.29, b: 0.27),
                accent: RGBA(r: 0.98, g: 0.74, b: 0.18)
            )
        }
    }
}
