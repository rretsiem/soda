import Foundation

public struct RGBA: Sendable, Equatable, Hashable {
    public let r: Double
    public let g: Double
    public let b: Double
    public let a: Double

    public static let black = RGBA(r: 0, g: 0, b: 0)
    public static let white = RGBA(r: 1, g: 1, b: 1)

    public init(r: Double, g: Double, b: Double, a: Double = 1.0) {
        self.r = r
        self.g = g
        self.b = b
        self.a = a
    }

    public init(hex: UInt32, a: Double = 1.0) {
        self.r = Double((hex >> 16) & 0xFF) / 255.0
        self.g = Double((hex >> 8) & 0xFF) / 255.0
        self.b = Double(hex & 0xFF) / 255.0
        self.a = a
    }

    public func composited(over background: RGBA) -> RGBA {
        let outA = a + background.a * (1.0 - a)
        guard outA > 0 else { return RGBA(r: 0, g: 0, b: 0, a: 0) }
        return RGBA(
            r: (r * a + background.r * background.a * (1.0 - a)) / outA,
            g: (g * a + background.g * background.a * (1.0 - a)) / outA,
            b: (b * a + background.b * background.a * (1.0 - a)) / outA,
            a: outA
        )
    }

    /// Lowercase `#rrggbb` string (for opaque colors; ignores alpha).
    public var hex: String {
        let ri = Int((min(max(r, 0), 1) * 255.0).rounded())
        let gi = Int((min(max(g, 0), 1) * 255.0).rounded())
        let bi = Int((min(max(b, 0), 1) * 255.0).rounded())
        return String(format: "#%02x%02x%02x", ri, gi, bi)
    }
}
