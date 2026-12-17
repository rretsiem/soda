import Foundation

public struct ChangeSet: Sendable, Equatable {
    public let token: UUID
    public let changedIDs: [String]

    public init(token: UUID = UUID(), changedIDs: [String]) {
        self.token = token
        self.changedIDs = changedIDs
    }
}

public enum BlockDiff {
    /// Returns IDs of blocks in `new` that are absent from `old` or unequal to their
    /// previous value, preserving document order.
    public static func changedIDs(old: [MarkdownBlock], new: [MarkdownBlock]) -> [String] {
        let previousByID = Dictionary(old.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return new.compactMap { block in
            previousByID[block.id] == block ? nil : block.id
        }
    }
}
