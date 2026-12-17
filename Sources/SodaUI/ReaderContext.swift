import Foundation
import SodaCore
import SwiftUI

public struct ReaderContext: Sendable {
    public var theme: SodaTheme
    public var scheme: SchemeKind
    public var palette: ThemePalette
    public var syntaxPalette: SyntaxPalette
    public var typography: Typography
    public var fontScale: Double
    public var baseDirectory: URL?
    public var mermaidEnabled: Bool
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
        self.onToggleCheckbox = onToggleCheckbox
        self.highlight = highlight
    }
}

extension EnvironmentValues {
    @Entry public var reader = ReaderContext.default
}
