import Foundation
import SodaCore
import SodaUI
import SwiftUI
import Testing

@Suite("SodaUI")
struct SodaUITests {
    @Test("Every theme and scheme maps to an opaque palette and converts to Color")
    func palettesAreOpaqueAndMapToColor() {
        for theme in SodaTheme.allCases {
            for scheme in SchemeKind.allCases {
                let palette = theme.palette(for: scheme)
                for channel in [palette.background, palette.codeBackground, palette.text, palette.secondaryText, palette.border, palette.accent] {
                    #expect(channel.a == 1.0, "Expected opaque color for \(theme.rawValue)/\(scheme.rawValue)")
                    #expect(channel.hex.count == 7)
                    _ = Color(channel)
                }
                let syntax = SyntaxPalette.palette(for: theme, scheme: scheme)
                #expect(syntax.warning.a == 1.0)
                #expect(syntax.diffAddedBackground.a == 1.0)
                #expect(syntax.diffRemovedBackground.a == 1.0)
            }
        }
    }

    @Test("SchemeKind and ReaderContext defaults map cleanly")
    func contextAndSchemeMapping() {
        #expect(SchemeKind(.light) == .light)
        #expect(SchemeKind(.dark) == .dark)
        #expect(SodaAppearance.system.colorScheme == nil)
        #expect(SodaAppearance.light.colorScheme == .light)
        #expect(SodaAppearance.dark.colorScheme == .dark)
        #expect(SodaFontStyle.sans.design == .default)
        #expect(SodaFontStyle.serif.design == .serif)

        let ctx = ReaderContext.default
        #expect(ctx.theme == .default)
        #expect(ctx.scheme == .light)
        #expect(ctx.fontScale == FontScale.defaultValue)
        #expect(ctx.mermaidEnabled)
        #expect(ctx.onToggleCheckbox == nil)
    }

    @Test("AppSettings setters validate inputs and clamp font scale")
    func appSettingsSetters() {
        let suiteName = "local.soda.test.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        #expect(AppSettings.setTheme("nord", in: defaults))
        #expect(defaults.string(forKey: AppSettings.theme) == "nord")
        #expect(!AppSettings.setTheme("nope", in: defaults))
        #expect(defaults.string(forKey: AppSettings.theme) == "nord")

        #expect(AppSettings.setAppearance("dark", in: defaults))
        #expect(defaults.string(forKey: AppSettings.appearance) == "dark")
        #expect(!AppSettings.setAppearance("neon", in: defaults))

        #expect(AppSettings.toggleAutoFollow(in: defaults) == true)
        #expect(AppSettings.toggleAutoFollow(in: defaults) == false)

        #expect(AppSettings.adjustFontScale(delta: 20, in: defaults) == FontScale.range.upperBound)
        #expect(AppSettings.adjustFontScale(delta: -20, in: defaults) == FontScale.range.lowerBound)
        #expect(AppSettings.adjustFontScale(delta: 0, in: defaults) == FontScale.defaultValue)
    }
}
