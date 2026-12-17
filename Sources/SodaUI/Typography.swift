#if canImport(AppKit)
import AppKit
#elseif canImport(UIKit)
import UIKit
#endif
import CoreText
import SodaCore
import SwiftUI

/// Vertical spacing above and below a top-level Markdown block, in points.
public struct BlockSpacing: Sendable, Equatable {
    public let top: CGFloat
    public let bottom: CGFloat

    public init(top: CGFloat, bottom: CGFloat) {
        self.top = top
        self.bottom = bottom
    }
}

/// Type scale, font selection, line heights, tracking, and block spacing for the reader.
///
/// Baseline values at 100% (`fontScale == 1.0`). `fontScale` multiplies sizes and block spacing,
/// **never** tracking.
///
/// | Role        | Size        | Weight          | Tracking | Line height | Above / below |
/// |-------------|-------------|-----------------|----------|-------------|---------------|
/// | Body        | 16          | regular         | 0        | 1.6         | 0 / 14        |
/// | H1          | 30          | bold            | -0.4     | 1.2         | 28 / 10       |
/// | H2          | 24          | bold            | -0.3     | 1.25        | 26 / 8        |
/// | H3          | 20          | semibold        | -0.2     | 1.3         | 22 / 6        |
/// | H4          | 17          | semibold        | 0        | 1.35        | 18 / 4        |
/// | H5          | 15          | semibold        | 0        | 1.4         | 16 / 4        |
/// | H6          | 14          | semibold        | 0        | 1.4         | 16 / 4        |
/// | Code block  | 13.5 mono   | regular         | 0        | 1.5         | 14 / 14       |
/// | Inline code | 0.9× parent | regular         | 0        | inherits    | —             |
/// | Table       | 13.5        | header semibold | 0        | 1.4         | 14 / 14       |
public struct Typography: Sendable, Equatable {
    public static let defaultBodyFont = "System"
    public static let newYorkBodyFont = "New York"
    public static let defaultMonoFont = "SF Mono"

    public static let curatedBodyFonts = ["Charter", "Iowan Old Style", "Georgia", "Palatino"]
    public static let curatedMonoFonts = ["JetBrains Mono", "Fira Code", "Cascadia Code", "Menlo", "Monaco"]

    public static let bodySize: CGFloat = 16
    public static let codeSize: CGFloat = 13.5
    public static let inlineCodeRatio: CGFloat = 0.9
    public static let tableSize: CGFloat = 13.5

    public var fontStyle: SodaFontStyle
    public var bodyFontName: String
    public var monoFontName: String
    public var codeLigatures: Bool

    public static let `default` = Typography()

    public init(
        fontStyle: SodaFontStyle = .sans,
        bodyFontName: String = AppSettings.defaultBodyFont,
        monoFontName: String = AppSettings.defaultMonoFont,
        codeLigatures: Bool = AppSettings.defaultCodeLigatures
    ) {
        self.fontStyle = fontStyle
        self.bodyFontName = bodyFontName
        self.monoFontName = monoFontName
        self.codeLigatures = codeLigatures
    }

    // MARK: - Curated font discovery & fallback

    #if canImport(AppKit)
    private typealias PlatformFont = NSFont
    public typealias PlatformFontDescriptor = NSFontDescriptor
    private static let cachedInstalledFamilies: Set<String> = Set(NSFontManager.shared.availableFontFamilies)
    #elseif canImport(UIKit)
    private typealias PlatformFont = UIFont
    public typealias PlatformFontDescriptor = UIFontDescriptor
    private static let cachedInstalledFamilies: Set<String> = Set(UIFont.familyNames)
    #endif

    // NSCache is documented thread-safe; platform font instances are immutable once created.
    private nonisolated(unsafe) static let codeFontCache: NSCache<NSString, PlatformFont> = {
        let cache = NSCache<NSString, PlatformFont>()
        cache.countLimit = 64
        return cache
    }()

    public static func availableBodyFonts(
        installed: (some Collection<String>)? = Optional<[String]>.none
    ) -> [String] {
        let installedSet = installed.map(Set.init) ?? cachedInstalledFamilies
        return [defaultBodyFont, newYorkBodyFont] + curatedBodyFonts.filter { installedSet.contains($0) }
    }

    public static func availableMonoFonts(
        installed: (some Collection<String>)? = Optional<[String]>.none
    ) -> [String] {
        let installedSet = installed.map(Set.init) ?? cachedInstalledFamilies
        return [defaultMonoFont] + curatedMonoFonts.filter { installedSet.contains($0) }
    }

    public static func resolvedBodyFont(
        _ name: String,
        installed: (some Collection<String>)? = Optional<[String]>.none
    ) -> String {
        if name.isEmpty || name == defaultBodyFont { return defaultBodyFont }
        if name == newYorkBodyFont { return newYorkBodyFont }
        guard curatedBodyFonts.contains(name) else { return defaultBodyFont }
        let installedSet = installed.map(Set.init) ?? cachedInstalledFamilies
        return installedSet.contains(name) ? name : defaultBodyFont
    }

    public static func resolvedMonoFont(
        _ name: String,
        installed: (some Collection<String>)? = Optional<[String]>.none
    ) -> String {
        if name.isEmpty || name == defaultMonoFont { return defaultMonoFont }
        guard curatedMonoFonts.contains(name) else { return defaultMonoFont }
        let installedSet = installed.map(Set.init) ?? cachedInstalledFamilies
        return installedSet.contains(name) ? name : defaultMonoFont
    }

    // MARK: - Fonts

    public func proseFont(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if bodyFontName.isEmpty {
            return .system(size: size, weight: weight, design: fontStyle.design)
        }
        switch Self.resolvedBodyFont(bodyFontName) {
        case Self.defaultBodyFont:
            return .system(size: size, weight: weight, design: .default)
        case Self.newYorkBodyFont:
            return .system(size: size, weight: weight, design: .serif)
        case let family:
            return .custom(family, size: size).weight(weight)
        }
    }

    public func bodyFont(scale: Double) -> Font {
        proseFont(size: Self.bodySize * scale)
    }

    public func headingSize(level: Int, scale: Double) -> CGFloat {
        let base: CGFloat = switch level {
        case 1: 30
        case 2: 24
        case 3: 20
        case 4: 17
        case 5: 15
        default: 14
        }
        return base * scale
    }

    public func headingFont(level: Int, scale: Double) -> Font {
        proseFont(size: headingSize(level: level, scale: scale), weight: level <= 2 ? .bold : .semibold)
    }

    public func codeFontDescriptor(size: CGFloat) -> PlatformFontDescriptor {
        let resolved = Self.resolvedMonoFont(monoFontName)
        let base: PlatformFont
        if resolved == Self.defaultMonoFont {
            base = PlatformFont.monospacedSystemFont(ofSize: size, weight: .regular)
        } else {
            #if canImport(AppKit)
            // weight 5 is AppKit's regular weight; family lookup handles fonts whose PostScript name differs.
            base = NSFontManager.shared.font(withFamily: resolved, traits: [], weight: 5, size: size)
                ?? NSFont(name: resolved, size: size)
                ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
            #elseif canImport(UIKit)
            base = UIFont(name: resolved, size: size)
                ?? UIFont.monospacedSystemFont(ofSize: size, weight: .regular)
            #endif
        }
        #if canImport(AppKit)
        let features: [[NSFontDescriptor.FeatureKey: Int]] = [
            [
                .typeIdentifier: kLigaturesType,
                .selectorIdentifier: codeLigatures ? kCommonLigaturesOnSelector : kCommonLigaturesOffSelector
            ],
            [
                .typeIdentifier: kContextualAlternatesType,
                .selectorIdentifier: codeLigatures ? kContextualAlternatesOnSelector : kContextualAlternatesOffSelector
            ]
        ]
        return base.fontDescriptor.addingAttributes([.featureSettings: features])
        #elseif canImport(UIKit)
        let features: [[UIFontDescriptor.FeatureKey: Int]] = [
            [
                .type: kLigaturesType,
                .selector: codeLigatures ? kCommonLigaturesOnSelector : kCommonLigaturesOffSelector
            ],
            [
                .type: kContextualAlternatesType,
                .selector: codeLigatures ? kContextualAlternatesOnSelector : kContextualAlternatesOffSelector
            ]
        ]
        return base.fontDescriptor.addingAttributes([.featureSettings: features])
        #endif
    }

    private func codePlatformFont(size: CGFloat) -> PlatformFont {
        let key = "\(monoFontName):\(codeLigatures):\(Int((size * 100).rounded()))" as NSString
        if let cached = Self.codeFontCache.object(forKey: key) {
            return cached
        }
        let descriptor = codeFontDescriptor(size: size)
        #if canImport(AppKit)
        let font = NSFont(descriptor: descriptor, size: size) ?? NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        #elseif canImport(UIKit)
        let font = UIFont(descriptor: descriptor, size: size)
        #endif
        Self.codeFontCache.setObject(font, forKey: key)
        return font
    }

    #if canImport(AppKit)
    public func codeNSFont(size: CGFloat) -> NSFont {
        codePlatformFont(size: size)
    }
    #endif

    public func codeFont(size: CGFloat) -> Font {
        Font(codePlatformFont(size: size) as CTFont)
    }

    public func codeFont(scale: Double) -> Font {
        codeFont(size: Self.codeSize * scale)
    }

    public func inlineCodeFont(surroundingSize: CGFloat) -> Font {
        codeFont(size: surroundingSize * Self.inlineCodeRatio)
    }

    public func tableHeaderFont(scale: Double) -> Font {
        proseFont(size: Self.tableSize * scale, weight: .semibold)
    }

    public func tableCellFont(scale: Double) -> Font {
        proseFont(size: Self.tableSize * scale)
    }

    public func listMarkerFont(scale: Double) -> Font {
        proseFont(size: 15 * scale, weight: .medium)
    }

    public func checkboxFont(scale: Double) -> Font {
        .system(size: 15 * scale)
    }

    public func calloutTitleFont(scale: Double) -> Font {
        proseFont(size: 14 * scale, weight: .bold)
    }

    public func calloutIconFont(scale: Double) -> Font {
        .system(size: 14 * scale, weight: .semibold)
    }

    public func metadataFont(scale: Double, weight: Font.Weight = .regular) -> Font {
        proseFont(size: 13 * scale, weight: weight)
    }

    public func metadataCaptionFont(scale: Double) -> Font {
        proseFont(size: 12 * scale)
    }

    public func metadataChevronFont(scale: Double) -> Font {
        .system(size: 11 * scale, weight: .semibold)
    }

    public func codeLanguageFont() -> Font {
        .system(size: 11, weight: .medium, design: .monospaced)
    }

    public func chromeIconFont() -> Font {
        .system(size: 11)
    }

    public func fallbackLabelFont() -> Font {
        proseFont(size: 13)
    }

    // MARK: - Tracking (never multiplied by fontScale)

    public var bodyTracking: CGFloat { 0 }

    public func headingTracking(level: Int) -> CGFloat {
        switch level {
        case 1: -0.4
        case 2: -0.3
        case 3: -0.2
        default: 0
        }
    }

    // MARK: - Line height multiples

    public var bodyLineHeight: CGFloat { 1.6 }
    public var codeLineHeight: CGFloat { 1.5 }
    public var tableLineHeight: CGFloat { 1.4 }

    public func headingLineHeight(level: Int) -> CGFloat {
        switch level {
        case 1: 1.2
        case 2: 1.25
        case 3: 1.3
        case 4: 1.35
        default: 1.4
        }
    }

    // MARK: - Block spacing

    public func frontmatterBottomSpacing(scale: Double) -> CGFloat {
        14 * scale
    }

    public func blockSpacing(for block: MarkdownBlock, scale: Double) -> BlockSpacing {
        let (top, bottom): (CGFloat, CGFloat) = switch block {
        case .paragraph, .list:
            (0, 14)
        case .heading(_, let level, _, _):
            switch level {
            case 1: (28, 10)
            case 2: (26, 8)
            case 3: (22, 6)
            case 4: (18, 4)
            default: (16, 4)
            }
        case .codeBlock, .table, .blockQuote, .callout, .thematicBreak, .image:
            (14, 14)
        }
        return BlockSpacing(top: top * scale, bottom: bottom * scale)
    }
}
