import Foundation

public enum MermaidTheme {
    private static let fontFamily = "-apple-system, BlinkMacSystemFont, sans-serif"

    /// Theme variables for Mermaid's `base` theme. Colors are `#rrggbb` hex strings.
    public static func variables(palette: ThemePalette, scheme: SchemeKind) -> [String: String] {
        [
            "darkMode": scheme == .dark ? "true" : "false",
            "background": palette.background.hex,
            "primaryColor": palette.codeBackground.hex,
            "primaryTextColor": palette.text.hex,
            "primaryBorderColor": palette.secondaryText.hex,
            "lineColor": palette.secondaryText.hex,
            "secondaryColor": palette.border.hex,
            "tertiaryColor": palette.background.hex,
            "fontFamily": fontFamily
        ]
    }
}
