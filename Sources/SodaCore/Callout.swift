import Foundation

public enum CalloutKind: String, CaseIterable, Sendable, Equatable {
    case note
    case tip
    case important
    case warning
    case caution

    public var label: String {
        switch self {
        case .note: "Note"
        case .tip: "Tip"
        case .important: "Important"
        case .warning: "Warning"
        case .caution: "Caution"
        }
    }

    public var symbolName: String {
        switch self {
        case .note: "info.circle"
        case .tip: "lightbulb"
        case .important: "exclamationmark.bubble"
        case .warning: "exclamationmark.triangle"
        case .caution: "exclamationmark.octagon"
        }
    }
}

public enum Callout {
    public static func extract(from blocks: [MarkdownBlock]) -> (CalloutKind, [MarkdownBlock])? {
        guard case .paragraph(let id, var content) = blocks.first else {
            return nil
        }

        let plain = String(content.characters)
        guard plain.hasPrefix("[!"),
              let closeBracket = plain.firstIndex(of: "]") else {
            return nil
        }

        let tagStart = plain.index(plain.startIndex, offsetBy: 2)
        let tag = plain[tagStart..<closeBracket].lowercased()
        guard let kind = CalloutKind(rawValue: tag) else {
            return nil
        }

        let markerCount = plain.distance(from: plain.startIndex, to: plain.index(after: closeBracket))
        var removeEnd = content.characters.index(content.startIndex, offsetBy: markerCount)
        while removeEnd < content.endIndex, content.characters[removeEnd].isWhitespace {
            removeEnd = content.characters.index(after: removeEnd)
        }
        content.removeSubrange(content.startIndex..<removeEnd)

        var remaining = Array(blocks.dropFirst())
        if !content.characters.isEmpty {
            remaining.insert(.paragraph(id: id, content: content), at: 0)
        }
        return (kind, remaining)
    }
}
