import Foundation

public struct Frontmatter: Sendable, Equatable {
    public let raw: String

    public init(raw: String) {
        self.raw = raw
    }

    public static func split(_ source: String) -> (Frontmatter?, String) {
        (nil, source)
    }
}
