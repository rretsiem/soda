import Foundation

public enum CalloutPalette {
    /// Returns the rail color, title/icon color, and tint opacity for `kind` in `scheme`.
    /// Colors are tuned once per scheme to satisfy WCAG 2.2 AA and APCA thresholds
    /// across all six `SodaTheme` palettes (light tint is 0.06 so Solarized light body text stays >= 4.5:1).
    public static func colors(
        for kind: CalloutKind,
        scheme: SchemeKind
    ) -> (rail: RGBA, title: RGBA, tintAlpha: Double) {
        switch (kind, scheme) {
        case (.note, .light):      (RGBA(hex: 0x1D6CE0), RGBA(hex: 0x0A47A3), 0.06)
        case (.tip, .light):       (RGBA(hex: 0x1A7F37), RGBA(hex: 0x116329), 0.06)
        case (.important, .light): (RGBA(hex: 0x7D42E0), RGBA(hex: 0x5B21B6), 0.06)
        case (.warning, .light):   (RGBA(hex: 0x9A6700), RGBA(hex: 0x744C00), 0.06)
        case (.caution, .light):   (RGBA(hex: 0xD62839), RGBA(hex: 0xA40E26), 0.06)

        case (.note, .dark):       (RGBA(hex: 0x58A6FF), RGBA(hex: 0x99CCFF), 0.10)
        case (.tip, .dark):        (RGBA(hex: 0x3FB950), RGBA(hex: 0x7EE28B), 0.10)
        case (.important, .dark):  (RGBA(hex: 0xA371F7), RGBA(hex: 0xD2B8FF), 0.10)
        case (.warning, .dark):    (RGBA(hex: 0xD29922), RGBA(hex: 0xF0C65B), 0.10)
        case (.caution, .dark):    (RGBA(hex: 0xF85149), RGBA(hex: 0xFFB3AE), 0.10)
        }
    }
}
