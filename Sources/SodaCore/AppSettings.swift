import Foundation

public enum FontScale {
    public static let defaultValue: Double = 1.0
    public static let range: ClosedRange<Double> = 0.7...1.8
    public static let step: Double = 0.05
    public static let zoomStep: Double = 0.1
}

public enum ReadingWidth: String, CaseIterable, Identifiable, Sendable {
    case narrow
    case medium
    case wide

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .narrow: "Narrow"
        case .medium: "Medium"
        case .wide: "Wide"
        }
    }

    public var points: Double {
        switch self {
        case .narrow: 600
        case .medium: 740
        case .wide: 920
        }
    }
}

public enum AppSettings {
    public static let appearance = "soda.appearance"
    public static let theme = "soda.theme"
    public static let fontStyle = "soda.fontStyle"
    public static let fontScale = "soda.fontScale"
    public static let readingWidth = "soda.readingWidth"
    public static let checkboxWriteBack = "soda.checkboxWriteBack"
    public static let restoreLastFile = "soda.restoreLastFile"
    public static let autoFollow = "soda.autoFollow"
    public static let bodyFont = "soda.bodyFont"
    public static let monoFont = "soda.monoFont"
    public static let codeLigatures = "soda.codeLigatures"
    public static let recentFiles = "soda.recentFiles"

    public static let defaultAppearance: SodaAppearance = .system
    public static let defaultTheme: SodaTheme = .default
    public static let defaultFontStyle: SodaFontStyle = .sans
    public static let defaultReadingWidth: ReadingWidth = .medium
    public static let defaultCheckboxWriteBack = true
    public static let defaultRestoreLastFile = false
    public static let defaultAutoFollow = false
    public static let defaultBodyFont = ""
    public static let defaultMonoFont = ""
    public static let defaultCodeLigatures = false

    @discardableResult
    public static func setTheme(_ raw: String, in defaults: UserDefaults = .standard) -> Bool {
        guard SodaTheme(rawValue: raw) != nil else { return false }
        defaults.set(raw, forKey: theme)
        return true
    }

    @discardableResult
    public static func setAppearance(_ raw: String, in defaults: UserDefaults = .standard) -> Bool {
        guard SodaAppearance(rawValue: raw) != nil else { return false }
        defaults.set(raw, forKey: appearance)
        return true
    }

    @discardableResult
    public static func toggleAutoFollow(in defaults: UserDefaults = .standard) -> Bool {
        let next = !defaults.bool(forKey: autoFollow)
        defaults.set(next, forKey: autoFollow)
        return next
    }

    @discardableResult
    public static func adjustFontScale(delta: Double, in defaults: UserDefaults = .standard) -> Double {
        if delta == 0 {
            defaults.set(FontScale.defaultValue, forKey: fontScale)
            return FontScale.defaultValue
        }
        let current = defaults.object(forKey: fontScale) as? Double ?? FontScale.defaultValue
        let stepped = ((current + delta * FontScale.zoomStep) * 100).rounded() / 100
        let clamped = min(FontScale.range.upperBound, max(FontScale.range.lowerBound, stepped))
        defaults.set(clamped, forKey: fontScale)
        return clamped
    }
}
