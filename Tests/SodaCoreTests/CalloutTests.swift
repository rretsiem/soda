import Foundation
import SodaCore
import Testing

@Suite("Callout")
struct CalloutTests {
    @Test("Recognizes all five callout kinds case-insensitively with expected labels and symbols")
    func recognizesAllFiveKinds() {
        let expected: [(marker: String, kind: CalloutKind, label: String, symbol: String)] = [
            ("[!NOTE]", .note, "Note", "info.circle"),
            ("[!tip]", .tip, "Tip", "lightbulb"),
            ("[!Important]", .important, "Important", "exclamationmark.bubble"),
            ("[!WARNING]", .warning, "Warning", "exclamationmark.triangle"),
            ("[!caution]", .caution, "Caution", "exclamationmark.octagon"),
        ]

        for entry in expected {
            let parsed = ParsedMarkdown.parse("> \(entry.marker)\n> Details here")
            guard case .callout(_, let kind, let blocks) = parsed.blocks.first else {
                Issue.record("Expected callout for \(entry.marker)")
                continue
            }
            #expect(kind == entry.kind)
            #expect(kind.label == entry.label)
            #expect(kind.symbolName == entry.symbol)
            #expect(blocks.count == 1)
            #expect(blocks[0].plainText == "Details here")
        }
    }

    @Test("Drops empty marker paragraph when followed by separate paragraphs")
    func dropsEmptyMarkerParagraph() {
        let md = """
        > [!NOTE]
        >
        > First paragraph.
        >
        > Second paragraph.
        """
        let parsed = ParsedMarkdown.parse(md)
        guard case .callout(_, .note, let blocks) = parsed.blocks.first else {
            Issue.record("Expected note callout")
            return
        }
        #expect(blocks.count == 2)
        #expect(blocks[0].plainText == "First paragraph.")
        #expect(blocks[1].plainText == "Second paragraph.")
    }

    @Test("Preserves inline attributes and trailing child blocks after stripping marker")
    func preservesInlineAttributesAndChildBlocks() {
        let md = """
        > [!TIP] Run `swift test` and see [docs](https://example.com).
        >
        > - One
        > - Two
        """
        let parsed = ParsedMarkdown.parse(md)
        guard case .callout(_, .tip, let blocks) = parsed.blocks.first else {
            Issue.record("Expected tip callout")
            return
        }
        #expect(blocks.count == 2)

        guard case .paragraph(_, let content) = blocks[0] else {
            Issue.record("Expected paragraph at index 0")
            return
        }
        #expect(String(content.characters) == "Run swift test and see docs.")

        let codeRun = content.runs.first { $0.inlinePresentationIntent?.contains(.code) == true }
        #expect(codeRun.map { String(content[$0.range].characters) } == "swift test")

        let linkRun = content.runs.first { $0.link == URL(string: "https://example.com") }
        #expect(linkRun.map { String(content[$0.range].characters) } == "docs")

        if case .list(_, false, 1, let items) = blocks[1] {
            #expect(items.count == 2)
        } else {
            Issue.record("Expected unordered list at index 1")
        }
    }

    @Test("Extracts callouts inside nested blockquotes")
    func extractsNestedCallout() {
        let parsed = ParsedMarkdown.parse("> Outer\n>\n> > [!WARNING] Inner")
        guard case .blockQuote(_, let outerChildren) = parsed.blocks.first,
              outerChildren.count == 2,
              case .callout(_, .warning, let innerChildren) = outerChildren[1] else {
            Issue.record("Expected warning callout nested inside blockquote")
            return
        }
        #expect(innerChildren.map(\.plainText) == ["Inner"])
    }

    @Test("Leaves unknown markers, plain quotes, and list-leading quotes unchanged")
    func leavesNonCalloutsUnchanged() {
        let unknown = ParsedMarkdown.parse("> [!FOO] Not a callout")
        guard case .blockQuote(_, let unknownBlocks) = unknown.blocks.first else {
            Issue.record("Expected plain blockquote for unknown marker")
            return
        }
        #expect(unknownBlocks.map(\.plainText) == ["[!FOO] Not a callout"])

        let plain = ParsedMarkdown.parse("> Just a quote")
        if case .blockQuote = plain.blocks.first {
            // expected
        } else {
            Issue.record("Expected plain blockquote")
        }

        let listQuote = ParsedMarkdown.parse("> - item")
        if case .blockQuote = listQuote.blocks.first {
            // expected
        } else {
            Issue.record("Expected plain blockquote for list-leading quote")
        }
    }

    @Test("CalloutPalette meets WCAG and APCA contrast thresholds across all 12 themes and 5 kinds")
    func contrastAcrossAllThemesAndKinds() {
        for theme in SodaTheme.allCases {
            for scheme in SchemeKind.allCases {
                let palette = theme.palette(for: scheme)
                for kind in CalloutKind.allCases {
                    let colors = CalloutPalette.colors(for: kind, scheme: scheme)
                    let tint = RGBA(
                        r: colors.rail.r,
                        g: colors.rail.g,
                        b: colors.rail.b,
                        a: colors.tintAlpha
                    ).composited(over: palette.background)

                    let tag = "\(theme.rawValue)/\(scheme.rawValue)/\(kind.rawValue)"

                    let titleWCAG = Contrast.wcagRatio(colors.title, tint)
                    #expect(titleWCAG >= 4.5, "title WCAG \(titleWCAG) < 4.5 for \(tag)")

                    let titleAPCA = abs(Contrast.apcaLc(text: colors.title, background: tint))
                    #expect(titleAPCA >= 60.0, "title APCA \(titleAPCA) < 60 for \(tag)")

                    let railWCAG = Contrast.wcagRatio(colors.rail, palette.background)
                    #expect(railWCAG >= 3.0, "rail WCAG \(railWCAG) < 3.0 for \(tag)")

                    let railAPCA = abs(Contrast.apcaLc(text: colors.rail, background: palette.background))
                    #expect(railAPCA >= 30.0, "rail APCA \(railAPCA) < 30 for \(tag)")

                    let bodyWCAG = Contrast.wcagRatio(palette.text, tint)
                    #expect(bodyWCAG >= 4.5, "body WCAG \(bodyWCAG) < 4.5 for \(tag)")
                }
            }
        }
    }
}
