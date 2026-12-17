import Foundation

public struct SyntaxPalette: Sendable, Equatable {
    public let keyword: RGBA
    public let string: RGBA
    public let comment: RGBA
    public let number: RGBA
    public let type: RGBA
    public let property: RGBA
    public let diffAdded: RGBA
    public let diffRemoved: RGBA
    public let diffHunk: RGBA
    public let diffAddedBackground: RGBA
    public let diffRemovedBackground: RGBA
    public let diffHunkBackground: RGBA
    public let warning: RGBA
    public let warningBackground: RGBA
    public let findHighlight: RGBA
    public let activeFindHighlight: RGBA

    public init(
        keyword: RGBA,
        string: RGBA,
        comment: RGBA,
        number: RGBA,
        type: RGBA,
        property: RGBA,
        diffAdded: RGBA,
        diffRemoved: RGBA,
        diffHunk: RGBA,
        diffAddedBackground: RGBA,
        diffRemovedBackground: RGBA,
        diffHunkBackground: RGBA,
        warning: RGBA,
        warningBackground: RGBA,
        findHighlight: RGBA,
        activeFindHighlight: RGBA
    ) {
        self.keyword = keyword
        self.string = string
        self.comment = comment
        self.number = number
        self.type = type
        self.property = property
        self.diffAdded = diffAdded
        self.diffRemoved = diffRemoved
        self.diffHunk = diffHunk
        self.diffAddedBackground = diffAddedBackground
        self.diffRemovedBackground = diffRemovedBackground
        self.diffHunkBackground = diffHunkBackground
        self.warning = warning
        self.warningBackground = warningBackground
        self.findHighlight = findHighlight
        self.activeFindHighlight = activeFindHighlight
    }

    public static func palette(for theme: SodaTheme, scheme: SchemeKind) -> SyntaxPalette {
        theme.syntaxPalette(for: scheme)
    }

    public func color(for kind: SyntaxTokenKind, palette: ThemePalette) -> RGBA {
        switch kind {
        case .plain: palette.text
        case .keyword: keyword
        case .string: string
        case .comment: comment
        case .number: number
        case .type: type
        case .property: property
        case .diffAdded: diffAdded
        case .diffRemoved: diffRemoved
        case .diffHunk: diffHunk
        case .diffMeta: palette.secondaryText
        }
    }

    public func diffBackground(for kind: SyntaxTokenKind) -> RGBA? {
        switch kind {
        case .diffAdded: diffAddedBackground
        case .diffRemoved: diffRemovedBackground
        case .diffHunk: diffHunkBackground
        default: nil
        }
    }
}

public extension SodaTheme {
    /// Returns a theme-matched syntax palette whose token colors meet WCAG AA (>= 4.5:1)
    /// and APCA contrast thresholds against this theme's `codeBackground` (and diff backgrounds).
    func syntaxPalette(for scheme: SchemeKind) -> SyntaxPalette {
        let base = palette(for: scheme)
        let isDark = (scheme == .dark)
        let diffAlpha = isDark ? 0.16 : 0.12
        let greenTint = isDark
            ? RGBA(r: 0.188, g: 0.820, b: 0.345, a: diffAlpha)
            : RGBA(r: 0.204, g: 0.780, b: 0.349, a: diffAlpha)
        let redTint = isDark
            ? RGBA(r: 1.0, g: 0.271, b: 0.227, a: diffAlpha)
            : RGBA(r: 1.0, g: 0.231, b: 0.188, a: diffAlpha)
        let hunkTint = RGBA(r: base.accent.r, g: base.accent.g, b: base.accent.b, a: 0.08)

        let tokens: SyntaxTokens = switch (self, scheme) {
        case (.default, .light):
            SyntaxTokens(kw: 0x9B2393, st: 0xC41A16, cm: 0x5D6C79, nm: 0x1C00CF, ty: 0x1C6B80, pr: 0x054FAD, da: 0x126329, dr: 0xA31A1F, dh: 0x0055B3, wn: 0x9A5700)
        case (.default, .dark):
            SyntaxTokens(kw: 0xD7A7F7, st: 0xFDA190, cm: 0x93A0AA, nm: 0xD1BF6B, ty: 0x70C7E6, pr: 0x89BDFC, da: 0x85E394, dr: 0xFDA7A2, dh: 0x86C1FF, wn: 0xFFA211)
        case (.paper, .light):
            SyntaxTokens(kw: 0x7C2D8C, st: 0xA63228, cm: 0x616770, nm: 0x2B4FA6, ty: 0x1E6B6B, pr: 0x22559C, da: 0x1B6B32, dr: 0xA62626, dh: 0x1D54B0, wn: 0x945200)
        case (.paper, .dark):
            SyntaxTokens(kw: 0xD3AAEC, st: 0xF3A695, cm: 0x989FAA, nm: 0xD4C074, ty: 0x7EC6C6, pr: 0x92BCF5, da: 0x82D995, dr: 0xF7AAA5, dh: 0x93C1FB, wn: 0xF5A827)
        case (.sepia, .light):
            SyntaxTokens(kw: 0x7A2E4D, st: 0x8C3B1E, cm: 0x6E5D4B, nm: 0x3D4F7A, ty: 0x2B5F52, pr: 0x5C4033, da: 0x245C2E, dr: 0x8F2424, dh: 0x7D3B14, wn: 0x8A4B08)
        case (.sepia, .dark):
            SyntaxTokens(kw: 0xE4AAC0, st: 0xEBAC8A, cm: 0xAD9C87, nm: 0xD9C27E, ty: 0x8CC5B3, pr: 0xBCB4E2, da: 0x92D69A, dr: 0xF3ADA8, dh: 0xECB27C, wn: 0xF0AD4E)
        case (.nord, .light):
            SyntaxTokens(kw: 0x49678D, st: 0x476F3A, cm: 0x4C566A, nm: 0x8A5282, ty: 0x2D6B6A, pr: 0x2E5D87, da: 0x2D6B3F, dr: 0x96323B, dh: 0x3B5E8C, wn: 0x8F5319)
        case (.nord, .dark):
            SyntaxTokens(kw: 0xB5C8DA, st: 0xB6CCA4, cm: 0xA7B0C1, nm: 0xD4BFD0, ty: 0xA9CCCB, pr: 0xA0CDD9, da: 0xC6D8B8, dr: 0xE8C4C7, dh: 0xA9D1DD, wn: 0xEBCB8B)
        case (.solarized, .light):
            SyntaxTokens(kw: 0x5F6E00, st: 0x1E726C, cm: 0x556A71, nm: 0xBD2971, ty: 0x826200, pr: 0x1D6CA2, da: 0x426D00, dr: 0xA91E1B, dh: 0x16649E, wn: 0x9E3A0E)
        case (.solarized, .dark):
            SyntaxTokens(kw: 0xAEC800, st: 0x49D0C5, cm: 0x96A4A6, nm: 0xECA9C9, ty: 0xEDB300, pr: 0x8BC3EA, da: 0xBDD900, dr: 0xF3B5B3, dh: 0x54D3C9, wn: 0xF2AA8B)
        case (.gruvbox, .light):
            SyntaxTokens(kw: 0x9D0006, st: 0x66610C, cm: 0x665C54, nm: 0x8F3F71, ty: 0x83550E, pr: 0x076678, da: 0x335E44, dr: 0x920006, dh: 0x065B6A, wn: 0xAA3903)
        case (.gruvbox, .dark):
            SyntaxTokens(kw: 0xFDABA1, st: 0xC3C728, cm: 0xB1A491, nm: 0xE4B4C1, ty: 0xFABD2F, pr: 0xAFC5BD, da: 0xD2D630, dr: 0xFDB8B0, dh: 0xACD19E, wn: 0xFEAC67)
        }

        let warningColor = RGBA(hex: tokens.wn)
        return SyntaxPalette(
            keyword: RGBA(hex: tokens.kw),
            string: RGBA(hex: tokens.st),
            comment: RGBA(hex: tokens.cm),
            number: RGBA(hex: tokens.nm),
            type: RGBA(hex: tokens.ty),
            property: RGBA(hex: tokens.pr),
            diffAdded: RGBA(hex: tokens.da),
            diffRemoved: RGBA(hex: tokens.dr),
            diffHunk: RGBA(hex: tokens.dh),
            diffAddedBackground: greenTint.composited(over: base.codeBackground),
            diffRemovedBackground: redTint.composited(over: base.codeBackground),
            diffHunkBackground: hunkTint.composited(over: base.codeBackground),
            warning: warningColor,
            warningBackground: RGBA(r: warningColor.r, g: warningColor.g, b: warningColor.b, a: 0.12).composited(over: base.background),
            findHighlight: isDark
                ? RGBA(r: 0.45, g: 0.36, b: 0.02, a: 0.55)
                : RGBA(r: 1.0, g: 0.86, b: 0.25, a: 0.45),
            activeFindHighlight: isDark
                ? RGBA(r: 0.58, g: 0.30, b: 0.0, a: 0.85)
                : RGBA(r: 1.0, g: 0.78, b: 0.10, a: 0.85)
        )
    }
}

private struct SyntaxTokens {
    let kw, st, cm, nm, ty, pr, da, dr, dh, wn: UInt32
}
