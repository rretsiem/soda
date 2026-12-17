import Foundation
import SodaCore
import Testing

@Suite("ThemeContrast")
struct ThemeContrastTests {
    static let allPalettes: [(SodaTheme, SchemeKind)] = SodaTheme.allCases.flatMap { theme in
        SchemeKind.allCases.map { (theme, $0) }
    }

    @Test("All 19 WCAG 2.2 AA and APCA rows pass", arguments: allPalettes)
    func contrastMatrix(theme: SodaTheme, scheme: SchemeKind) {
        let p = theme.palette(for: scheme)
        let s = theme.syntaxPalette(for: scheme)
        let tag = "\(theme.rawValue)/\(scheme.rawValue)"

        // 1-6: Base text, secondary text, and accent on page and code backgrounds.
        assertContrast("\(tag) #1 text/bg", fg: p.text, bg: p.background, wcag: 4.5, apca: 75)
        assertContrast("\(tag) #2 text/code", fg: p.text, bg: p.codeBackground, wcag: 4.5, apca: 75)
        assertContrast("\(tag) #3 secondary/bg", fg: p.secondaryText, bg: p.background, wcag: 4.5, apca: 45)
        assertContrast("\(tag) #4 secondary/code", fg: p.secondaryText, bg: p.codeBackground, wcag: 4.5, apca: 45)
        assertContrast("\(tag) #5 accent/bg", fg: p.accent, bg: p.background, wcag: 4.5, apca: 60)
        assertContrast("\(tag) #6 accent/code", fg: p.accent, bg: p.codeBackground, wcag: 4.5, apca: 60)

        // 7-8: Syntax tokens on code background.
        for (name, color) in [
            ("keyword", s.keyword), ("string", s.string), ("number", s.number),
            ("type", s.type), ("property", s.property)
        ] {
            assertContrast("\(tag) #7 \(name)/code", fg: color, bg: p.codeBackground, wcag: 4.5, apca: 60)
        }
        assertContrast("\(tag) #8 comment/code", fg: s.comment, bg: p.codeBackground, wcag: 4.5, apca: 45)

        // 9: Diff text on its composited diff background.
        assertContrast("\(tag) #9 diffAdded", fg: s.diffAdded, bg: s.diffAddedBackground, wcag: 4.5, apca: 60)
        assertContrast("\(tag) #9 diffRemoved", fg: s.diffRemoved, bg: s.diffRemovedBackground, wcag: 4.5, apca: 60)
        assertContrast("\(tag) #9 diffHunk", fg: s.diffHunk, bg: s.diffHunkBackground, wcag: 4.5, apca: 60)

        // 10-12: Callout titles, bodies, and rails across all 5 kinds.
        for kind in CalloutKind.allCases {
            let c = CalloutPalette.colors(for: kind, scheme: scheme)
            let tint = RGBA(r: c.rail.r, g: c.rail.g, b: c.rail.b, a: c.tintAlpha).composited(over: p.background)
            assertContrast("\(tag) #10 callout \(kind.rawValue) title", fg: c.title, bg: tint, wcag: 4.5, apca: 60)
            assertContrast("\(tag) #11 callout \(kind.rawValue) body", fg: p.text, bg: tint, wcag: 4.5, apca: 75)
            assertContrast("\(tag) #12 callout \(kind.rawValue) rail", fg: c.rail, bg: p.background, wcag: 3.0, apca: 30)
        }

        // 13: Text on inactive and active find match highlights (page and code backgrounds).
        for (bgName, bg) in [("bg", p.background), ("code", p.codeBackground)] {
            let matchBg = s.findHighlight.composited(over: bg)
            let activeBg = s.activeFindHighlight.composited(over: bg)
            assertContrast("\(tag) #13 find/\(bgName)", fg: p.text, bg: matchBg, wcag: 4.5, apca: 60)
            assertContrast("\(tag) #13 activeFind/\(bgName)", fg: p.text, bg: activeBg, wcag: 4.5, apca: 60)
        }

        // 14: Text on 14% accent change tint.
        let changeTint = RGBA(r: p.accent.r, g: p.accent.g, b: p.accent.b, a: 0.14).composited(over: p.background)
        assertContrast("\(tag) #14 changeTint", fg: p.text, bg: changeTint, wcag: 4.5, apca: 75)

        // 15: Checkbox glyphs on page background.
        assertContrast("\(tag) #15 checkbox unchecked", fg: p.secondaryText, bg: p.background, wcag: 3.0, apca: 30)
        assertContrast("\(tag) #15 checkbox checked", fg: p.accent, bg: p.background, wcag: 3.0, apca: 30)

        // 16-17: Increase Contrast variant.
        let ic = p.increasedContrast
        #expect(ic.secondaryText == p.text)
        #expect(ic.border == p.secondaryText)
        assertContrast("\(tag) #16 ic border/bg", fg: ic.border, bg: ic.background, wcag: 3.0, apca: 30)
        assertContrast("\(tag) #17 ic secondary/bg", fg: ic.secondaryText, bg: ic.background, wcag: 7.0, apca: 75)
        assertContrast("\(tag) #17 ic secondary/code", fg: ic.secondaryText, bg: ic.codeBackground, wcag: 7.0, apca: 75)

        // 18-19: Warning token on code background and text on warning banner background.
        assertContrast("\(tag) #18 warning/code", fg: s.warning, bg: p.codeBackground, wcag: 4.5, apca: 60)
        assertContrast("\(tag) #19 text/warningBg", fg: p.text, bg: s.warningBackground, wcag: 4.5, apca: 75)
    }

    private func assertContrast(
        _ label: String,
        fg: RGBA,
        bg: RGBA,
        wcag minWCAG: Double,
        apca minAPCA: Double,
        sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let ratio = Contrast.wcagRatio(fg, bg)
        let lc = abs(Contrast.apcaLc(text: fg, background: bg))
        #expect(ratio >= minWCAG, "\(label): WCAG \(String(format: "%.2f", ratio)) < \(minWCAG)", sourceLocation: sourceLocation)
        #expect(lc >= minAPCA, "\(label): APCA |Lc| \(String(format: "%.2f", lc)) < \(minAPCA)", sourceLocation: sourceLocation)
    }
}
