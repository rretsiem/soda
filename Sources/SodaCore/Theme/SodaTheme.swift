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

    /// Higher-contrast variant used when the system Increase Contrast setting is enabled.
    public var increasedContrast: ThemePalette {
        ThemePalette(
            background: background,
            codeBackground: codeBackground,
            text: text,
            secondaryText: text,
            border: secondaryText,
            accent: accent
        )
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
                secondaryText: RGBA(hex: 0x6E6E6E),
                border: RGBA(r: 0, g: 0, b: 0, a: 0.12).composited(over: bg),
                accent: RGBA(hex: 0x006ADE)
            )
        case (.default, .dark):
            let bg = RGBA(hex: 0x1E1E1E)
            return ThemePalette(
                background: bg,
                codeBackground: RGBA(r: 1, g: 1, b: 1, a: 0.05).composited(over: bg),
                text: RGBA(r: 1, g: 1, b: 1, a: 0.85).composited(over: bg),
                secondaryText: RGBA(hex: 0x9C9C9C),
                border: RGBA(r: 1, g: 1, b: 1, a: 0.12).composited(over: bg),
                accent: RGBA(hex: 0x7BBDFF)
            )

        case (.paper, .light):
            let bg = RGBA(r: 0.99, g: 0.99, b: 0.98)
            return ThemePalette(
                background: bg,
                codeBackground: RGBA(r: 0, g: 0, b: 0, a: 0.04).composited(over: bg),
                text: RGBA(r: 0.13, g: 0.14, b: 0.16),
                secondaryText: RGBA(hex: 0x696E78),
                border: RGBA(r: 0, g: 0, b: 0, a: 0.10).composited(over: bg),
                accent: RGBA(hex: 0x276AD5)
            )
        case (.paper, .dark):
            let bg = RGBA(r: 0.10, g: 0.11, b: 0.13)
            return ThemePalette(
                background: bg,
                codeBackground: RGBA(r: 1, g: 1, b: 1, a: 0.06).composited(over: bg),
                text: RGBA(r: 0.90, g: 0.91, b: 0.93),
                secondaryText: RGBA(hex: 0x959DAB),
                border: RGBA(r: 1, g: 1, b: 1, a: 0.12).composited(over: bg),
                accent: RGBA(hex: 0x85BCFC)
            )

        case (.sepia, .light):
            return ThemePalette(
                background: RGBA(r: 0.97, g: 0.94, b: 0.88),
                codeBackground: RGBA(r: 0.92, g: 0.88, b: 0.80),
                text: RGBA(r: 0.24, g: 0.19, b: 0.14),
                secondaryText: RGBA(hex: 0x71614E),
                border: RGBA(r: 0.78, g: 0.71, b: 0.60),
                accent: RGBA(hex: 0x9A5022)
            )
        case (.sepia, .dark):
            return ThemePalette(
                background: RGBA(r: 0.13, g: 0.11, b: 0.09),
                codeBackground: RGBA(r: 0.19, g: 0.16, b: 0.13),
                text: RGBA(r: 0.91, g: 0.86, b: 0.78),
                secondaryText: RGBA(hex: 0xAB9A85),
                border: RGBA(r: 0.31, g: 0.26, b: 0.21),
                accent: RGBA(hex: 0xE7AC7A)
            )

        case (.nord, .light):
            return ThemePalette(
                background: RGBA(r: 0.93, g: 0.94, b: 0.96),
                codeBackground: RGBA(r: 0.88, g: 0.90, b: 0.94),
                text: RGBA(r: 0.18, g: 0.20, b: 0.25),
                secondaryText: RGBA(hex: 0x5B677B),
                border: RGBA(r: 0.80, g: 0.84, b: 0.89),
                accent: RGBA(hex: 0x4C698B)
            )
        case (.nord, .dark):
            return ThemePalette(
                background: RGBA(r: 0.18, g: 0.20, b: 0.25),
                codeBackground: RGBA(r: 0.23, g: 0.26, b: 0.32),
                text: RGBA(r: 0.90, g: 0.91, b: 0.94),
                secondaryText: RGBA(r: 0.65, g: 0.70, b: 0.77),
                border: RGBA(r: 0.30, g: 0.34, b: 0.42),
                accent: RGBA(hex: 0x9DCBD9)
            )

        case (.solarized, .light):
            return ThemePalette(
                background: RGBA(r: 0.99, g: 0.96, b: 0.89),
                codeBackground: RGBA(r: 0.93, g: 0.91, b: 0.84),
                text: RGBA(hex: 0x073642),
                secondaryText: RGBA(hex: 0x5E6B6D),
                border: RGBA(r: 0.83, g: 0.81, b: 0.74),
                accent: RGBA(hex: 0x1E6DA3)
            )
        case (.solarized, .dark):
            return ThemePalette(
                background: RGBA(r: 0.00, g: 0.17, b: 0.21),
                codeBackground: RGBA(r: 0.03, g: 0.21, b: 0.26),
                text: RGBA(hex: 0xEEE8D5),
                secondaryText: RGBA(hex: 0x94A2A8),
                border: RGBA(r: 0.09, g: 0.28, b: 0.33),
                accent: RGBA(hex: 0x81C8C3)
            )

        case (.gruvbox, .light):
            return ThemePalette(
                background: RGBA(r: 0.98, g: 0.95, b: 0.78),
                codeBackground: RGBA(r: 0.92, g: 0.86, b: 0.70),
                text: RGBA(r: 0.24, g: 0.22, b: 0.21),
                secondaryText: RGBA(hex: 0x6A5F54),
                border: RGBA(r: 0.84, g: 0.77, b: 0.63),
                accent: RGBA(hex: 0x905004)
            )
        case (.gruvbox, .dark):
            return ThemePalette(
                background: RGBA(r: 0.16, g: 0.16, b: 0.16),
                codeBackground: RGBA(r: 0.24, g: 0.22, b: 0.21),
                text: RGBA(r: 0.92, g: 0.86, b: 0.70),
                secondaryText: RGBA(hex: 0xB0A290),
                border: RGBA(r: 0.31, g: 0.29, b: 0.27),
                accent: RGBA(r: 0.98, g: 0.74, b: 0.18)
            )
        }
    }
}
