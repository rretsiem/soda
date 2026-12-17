import SodaCore
import SwiftUI

extension Color {
    public init(_ rgba: RGBA) {
        self.init(.sRGB, red: rgba.r, green: rgba.g, blue: rgba.b, opacity: rgba.a)
    }
}

extension RGBA {
    public var color: Color {
        Color(self)
    }
}

extension SchemeKind {
    public init(_ colorScheme: ColorScheme) {
        self = (colorScheme == .dark) ? .dark : .light
    }
}

extension SodaAppearance {
    public var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

extension SodaFontStyle {
    public var design: Font.Design {
        switch self {
        case .sans: .default
        case .serif: .serif
        }
    }
}

extension Animation {
    public func unlessReduced(_ reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : self
    }
}
