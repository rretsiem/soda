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
    public let diffAddedBackground: RGBA
    public let diffRemovedBackground: RGBA
    public let diffHunkBackground: RGBA
    public let warning: RGBA
    public let warningBackground: RGBA
    public let findHighlight: RGBA

    public init(
        keyword: RGBA,
        string: RGBA,
        comment: RGBA,
        number: RGBA,
        type: RGBA,
        property: RGBA,
        diffAdded: RGBA,
        diffRemoved: RGBA,
        diffAddedBackground: RGBA,
        diffRemovedBackground: RGBA,
        diffHunkBackground: RGBA,
        warning: RGBA,
        warningBackground: RGBA,
        findHighlight: RGBA
    ) {
        self.keyword = keyword
        self.string = string
        self.comment = comment
        self.number = number
        self.type = type
        self.property = property
        self.diffAdded = diffAdded
        self.diffRemoved = diffRemoved
        self.diffAddedBackground = diffAddedBackground
        self.diffRemovedBackground = diffRemovedBackground
        self.diffHunkBackground = diffHunkBackground
        self.warning = warning
        self.warningBackground = warningBackground
        self.findHighlight = findHighlight
    }

    public static func palette(for theme: SodaTheme, scheme: SchemeKind) -> SyntaxPalette {
        let base = theme.palette(for: scheme)
        let isDark = (scheme == .dark)
        let diffAlpha = isDark ? 0.16 : 0.12
        let warningColor = isDark ? RGBA(r: 1.0, g: 0.624, b: 0.039) : RGBA(r: 1.0, g: 0.584, b: 0.0)
        let greenTint = isDark ? RGBA(r: 0.188, g: 0.820, b: 0.345, a: diffAlpha) : RGBA(r: 0.204, g: 0.780, b: 0.349, a: diffAlpha)
        let redTint = isDark ? RGBA(r: 1.0, g: 0.271, b: 0.227, a: diffAlpha) : RGBA(r: 1.0, g: 0.231, b: 0.188, a: diffAlpha)
        let hunkTint = RGBA(r: base.accent.r, g: base.accent.g, b: base.accent.b, a: 0.08)

        return SyntaxPalette(
            keyword: isDark ? RGBA(r: 0.80, g: 0.56, b: 0.96) : RGBA(r: 0.61, g: 0.14, b: 0.58),
            string: isDark ? RGBA(r: 0.99, g: 0.52, b: 0.44) : RGBA(r: 0.77, g: 0.10, b: 0.09),
            comment: isDark ? RGBA(r: 0.49, g: 0.55, b: 0.60) : RGBA(r: 0.42, g: 0.47, b: 0.51),
            number: isDark ? RGBA(r: 0.82, g: 0.75, b: 0.42) : RGBA(r: 0.11, g: 0.00, b: 0.81),
            type: isDark ? RGBA(r: 0.44, g: 0.78, b: 0.90) : RGBA(r: 0.11, g: 0.42, b: 0.50),
            property: isDark ? RGBA(r: 0.52, g: 0.73, b: 0.99) : RGBA(r: 0.02, g: 0.31, b: 0.68),
            diffAdded: isDark ? RGBA(r: 0.52, g: 0.89, b: 0.58) : RGBA(r: 0.07, g: 0.39, b: 0.16),
            diffRemoved: isDark ? RGBA(r: 0.99, g: 0.58, b: 0.56) : RGBA(r: 0.64, g: 0.10, b: 0.12),
            diffAddedBackground: greenTint.composited(over: base.codeBackground),
            diffRemovedBackground: redTint.composited(over: base.codeBackground),
            diffHunkBackground: hunkTint.composited(over: base.codeBackground),
            warning: warningColor,
            warningBackground: RGBA(r: warningColor.r, g: warningColor.g, b: warningColor.b, a: 0.12).composited(over: base.background),
            findHighlight: RGBA(r: 1.0, g: 0.80, b: 0.0, a: 0.45)
        )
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
        case .diffHunk: palette.accent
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
