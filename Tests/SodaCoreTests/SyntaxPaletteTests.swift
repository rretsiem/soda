import SodaCore
import Testing

@Suite("SyntaxPalette")
struct SyntaxPaletteTests {
    @Test("All 12 palettes meet WCAG 4.5:1 and APCA contrast thresholds")
    func contrastThresholds() {
        for theme in SodaTheme.allCases {
            for scheme in SchemeKind.allCases {
                let base = theme.palette(for: scheme)
                let syntax = theme.syntaxPalette(for: scheme)
                #expect(SyntaxPalette.palette(for: theme, scheme: scheme) == syntax)

                let label = "\(theme.rawValue)/\(scheme.rawValue)"

                let syntaxTokens: [(String, RGBA, Double)] = [
                    ("keyword", syntax.keyword, 60),
                    ("string", syntax.string, 60),
                    ("comment", syntax.comment, 45),
                    ("number", syntax.number, 60),
                    ("type", syntax.type, 60),
                    ("property", syntax.property, 60)
                ]
                for (name, color, minAPCA) in syntaxTokens {
                    #expect(color.a == 1.0, "\(label) \(name) must be opaque")
                    let ratio = Contrast.wcagRatio(color, base.codeBackground)
                    let lc = abs(Contrast.apcaLc(text: color, background: base.codeBackground))
                    #expect(ratio >= 4.5, "\(label) \(name) WCAG \(ratio) < 4.5")
                    #expect(lc >= minAPCA, "\(label) \(name) APCA |Lc| \(lc) < \(minAPCA)")
                }

                let diffPairs: [(String, RGBA, RGBA)] = [
                    ("diffAdded", syntax.diffAdded, syntax.diffAddedBackground),
                    ("diffRemoved", syntax.diffRemoved, syntax.diffRemovedBackground),
                    ("diffHunk", syntax.diffHunk, syntax.diffHunkBackground)
                ]
                for (name, fg, bg) in diffPairs {
                    #expect(fg.a == 1.0 && bg.a == 1.0, "\(label) \(name) must be opaque")
                    let ratio = Contrast.wcagRatio(fg, bg)
                    let lc = abs(Contrast.apcaLc(text: fg, background: bg))
                    #expect(ratio >= 4.5, "\(label) \(name) WCAG \(ratio) < 4.5")
                    #expect(lc >= 60, "\(label) \(name) APCA |Lc| \(lc) < 60")
                }

                #expect(syntax.color(for: .diffHunk, palette: base) == syntax.diffHunk)
                #expect(syntax.warning.a == 1.0, "\(label) warning must be opaque")
                let warningRatio = Contrast.wcagRatio(syntax.warning, base.codeBackground)
                #expect(warningRatio >= 4.5, "\(label) warning vs codeBackground WCAG \(warningRatio) < 4.5")
                let warningBannerRatio = Contrast.wcagRatio(syntax.warning, syntax.warningBackground)
                #expect(warningBannerRatio >= 4.5, "\(label) warning vs warningBackground WCAG \(warningBannerRatio) < 4.5")
            }
        }
    }

    @Test("MermaidTheme.variables matches literal dictionary for Paper light")
    func mermaidPaperLightVariables() {
        let palette = SodaTheme.paper.palette(for: .light)
        let variables = MermaidTheme.variables(palette: palette, scheme: .light)

        #expect(variables == [
            "darkMode": "false",
            "background": "#fcfcfa",
            "primaryColor": "#f2f2f0",
            "primaryTextColor": "#212429",
            "primaryBorderColor": "#707580",
            "lineColor": "#707580",
            "secondaryColor": "#e3e3e1",
            "tertiaryColor": "#fcfcfa",
            "fontFamily": "-apple-system, BlinkMacSystemFont, sans-serif"
        ])
    }
}
