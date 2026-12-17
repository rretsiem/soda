import Foundation

public enum CalloutKind: String, CaseIterable, Sendable, Equatable {
    case note
    case tip
    case important
    case warning
    case caution
}

public enum Callout {
    public static func extract(from blocks: [MarkdownBlock]) -> (CalloutKind, [MarkdownBlock])? {
        nil
    }
}
