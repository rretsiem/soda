import AppKit
import CoreText
import Foundation
import SodaCore
import SodaUI
import Testing

@Suite("Typography")
struct TypographyTests {
    @Test("Unknown, empty, or uninstalled body font resolves to System")
    func bodyFontFallback() {
        let installed = ["Georgia", "Comic Sans MS"]

        #expect(Typography.resolvedBodyFont("", installed: installed) == "System")
        #expect(Typography.resolvedBodyFont("System", installed: installed) == "System")
        #expect(Typography.resolvedBodyFont("New York", installed: installed) == "New York")
        #expect(Typography.resolvedBodyFont("Georgia", installed: installed) == "Georgia")
        #expect(Typography.resolvedBodyFont("Charter", installed: installed) == "System")
        #expect(Typography.resolvedBodyFont("Comic Sans MS", installed: installed) == "System")
        #expect(Typography.resolvedBodyFont("NoSuchFont", installed: installed) == "System")
    }

    @Test("Unknown, empty, or uninstalled mono font resolves to SF Mono")
    func monoFontFallback() {
        let installed = ["JetBrains Mono", "Courier New"]

        #expect(Typography.resolvedMonoFont("", installed: installed) == "SF Mono")
        #expect(Typography.resolvedMonoFont("SF Mono", installed: installed) == "SF Mono")
        #expect(Typography.resolvedMonoFont("JetBrains Mono", installed: installed) == "JetBrains Mono")
        #expect(Typography.resolvedMonoFont("Fira Code", installed: installed) == "SF Mono")
        #expect(Typography.resolvedMonoFont("Courier New", installed: installed) == "SF Mono")
        #expect(Typography.resolvedMonoFont("NoSuchMono", installed: installed) == "SF Mono")
    }

    @Test("Installed-font filter returns only defaults plus installed curated fonts")
    func availableFontFiltering() {
        let body = Typography.availableBodyFonts(installed: ["Palatino", "Helvetica", "Charter", "Arial"])
        #expect(body == ["System", "New York", "Charter", "Palatino"])

        let bodyEmpty = Typography.availableBodyFonts(installed: [])
        #expect(bodyEmpty == ["System", "New York"])

        let mono = Typography.availableMonoFonts(installed: ["Menlo", "Courier", "Fira Code", "Andale Mono"])
        #expect(mono == ["SF Mono", "Fira Code", "Menlo"])

        let monoEmpty = Typography.availableMonoFonts(installed: [])
        #expect(monoEmpty == ["SF Mono"])
    }

    @Test("fontScale multiplies sizes and spacing, never tracking")
    func scaleAndTracking() {
        let typography = Typography.default

        #expect(typography.headingSize(level: 1, scale: 1.0) == 30)
        #expect(typography.headingSize(level: 1, scale: 1.5) == 45)
        #expect(typography.headingTracking(level: 1) == -0.4)
        #expect(typography.headingTracking(level: 2) == -0.3)
        #expect(typography.headingTracking(level: 3) == -0.2)
        #expect(typography.headingTracking(level: 4) == 0)

        let h1 = MarkdownBlock.heading(id: "h1", level: 1, content: AttributedString("Title"), plainText: "Title")
        #expect(typography.blockSpacing(for: h1, scale: 1.0) == BlockSpacing(top: 28, bottom: 10))
        #expect(typography.blockSpacing(for: h1, scale: 1.5) == BlockSpacing(top: 42, bottom: 15))

        let paragraph = MarkdownBlock.paragraph(id: "p1", content: AttributedString("Body"))
        #expect(typography.blockSpacing(for: paragraph, scale: 1.0) == BlockSpacing(top: 0, bottom: 14))
        #expect(typography.bodyLineHeight == 1.6)
        #expect(Typography.inlineCodeRatio == 0.9)
    }

    @Test("Code font descriptor toggles liga and calt OpenType feature selectors")
    func codeLigatureFeatures() {
        func featureSelectors(for ligatures: Bool) -> [Int: Int] {
            let descriptor = Typography(codeLigatures: ligatures).codeFontDescriptor(size: 13.5)
            let settings = descriptor.object(forKey: .featureSettings) as? [[NSFontDescriptor.FeatureKey: Int]] ?? []
            var result: [Int: Int] = [:]
            for entry in settings {
                if let type = entry[.typeIdentifier], let selector = entry[.selectorIdentifier] {
                    result[type] = selector
                }
            }
            return result
        }

        let off = featureSelectors(for: false)
        #expect(off[kLigaturesType] == kCommonLigaturesOffSelector)
        #expect(off[kContextualAlternatesType] == kContextualAlternatesOffSelector)

        let on = featureSelectors(for: true)
        #expect(on[kLigaturesType] == kCommonLigaturesOnSelector)
        #expect(on[kContextualAlternatesType] == kContextualAlternatesOnSelector)
    }
}
