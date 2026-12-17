import Foundation
import SodaCore
import SwiftUI

public struct ReaderContext: Sendable, Equatable {
    public var theme: SodaTheme
    public var scheme: SchemeKind
    public var palette: ThemePalette
    public var syntaxPalette: SyntaxPalette
    public var typography: Typography
    public var fontScale: Double
    public var baseDirectory: URL?
    public var mermaidEnabled: Bool
    public var findQuery: String
    public var activeFindMatch: FindMatch?
    public var onToggleCheckbox: (@MainActor @Sendable (Int) -> Void)?
    public var highlight: @Sendable (AttributedString, _ runID: String) -> AttributedString

    public static let `default` = ReaderContext()

    public init(
        theme: SodaTheme = .default,
        scheme: SchemeKind = .light,
        palette: ThemePalette? = nil,
        syntaxPalette: SyntaxPalette? = nil,
        typography: Typography = .default,
        fontScale: Double = FontScale.defaultValue,
        baseDirectory: URL? = nil,
        mermaidEnabled: Bool = true,
        findQuery: String = "",
        activeFindMatch: FindMatch? = nil,
        onToggleCheckbox: (@MainActor @Sendable (Int) -> Void)? = nil,
        highlight: @escaping @Sendable (AttributedString, _ runID: String) -> AttributedString = { text, _ in text }
    ) {
        self.theme = theme
        self.scheme = scheme
        self.palette = palette ?? theme.palette(for: scheme)
        self.syntaxPalette = syntaxPalette ?? SyntaxPalette.palette(for: theme, scheme: scheme)
        self.typography = typography
        self.fontScale = fontScale
        self.baseDirectory = baseDirectory
        self.mermaidEnabled = mermaidEnabled
        self.findQuery = findQuery
        self.activeFindMatch = activeFindMatch
        self.onToggleCheckbox = onToggleCheckbox
        self.highlight = highlight
    }

    public static func == (lhs: ReaderContext, rhs: ReaderContext) -> Bool {
        lhs.theme == rhs.theme
            && lhs.scheme == rhs.scheme
            && lhs.palette == rhs.palette
            && lhs.syntaxPalette == rhs.syntaxPalette
            && lhs.typography == rhs.typography
            && lhs.fontScale == rhs.fontScale
            && lhs.baseDirectory == rhs.baseDirectory
            && lhs.mermaidEnabled == rhs.mermaidEnabled
            && lhs.findQuery == rhs.findQuery
            && lhs.activeFindMatch == rhs.activeFindMatch
            && (lhs.onToggleCheckbox != nil) == (rhs.onToggleCheckbox != nil)
    }
}

extension EnvironmentValues {
    @Entry public var reader = ReaderContext.default
}
