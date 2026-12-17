import SodaCore
import SwiftUI

public struct Typography: Sendable, Equatable {
    public var fontStyle: SodaFontStyle

    public static let `default` = Typography(fontStyle: .sans)

    public init(fontStyle: SodaFontStyle = .sans) {
        self.fontStyle = fontStyle
    }

    public func bodyFont(scale: Double) -> Font {
        .system(size: 16 * scale, design: fontStyle.design)
    }

    public func bodyLineSpacing(scale: Double) -> CGFloat {
        6 * scale
    }

    public func headingFont(level: Int, scale: Double) -> Font {
        let size: CGFloat = switch level {
        case 1: 30
        case 2: 24
        case 3: 20
        case 4: 17
        case 5: 15
        default: 14
        }
        return .system(size: size * scale, weight: level <= 2 ? .bold : .semibold, design: fontStyle.design)
    }

    public func headingTopPadding(level: Int) -> CGFloat {
        switch level {
        case 1: 12
        case 2: 18
        case 3: 14
        default: 8
        }
    }

    public func codeFont(scale: Double) -> Font {
        .system(size: 13.5 * scale, design: .monospaced)
    }

    public func codeLineSpacing(scale: Double) -> CGFloat {
        4 * scale
    }

    public func tableHeaderFont(scale: Double) -> Font {
        .system(size: 13.5 * scale, weight: .semibold, design: fontStyle.design)
    }

    public func tableCellFont(scale: Double) -> Font {
        .system(size: 13.5 * scale, design: fontStyle.design)
    }

    public func tableCellLineSpacing(scale: Double) -> CGFloat {
        3 * scale
    }

    public func listMarkerFont(scale: Double) -> Font {
        .system(size: 15 * scale, weight: .medium, design: fontStyle.design)
    }

    public func checkboxFont(scale: Double) -> Font {
        .system(size: 15 * scale)
    }
}
