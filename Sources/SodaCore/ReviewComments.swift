import Foundation

public struct ReviewComment: Sendable, Equatable, Identifiable {
    public let id: String
    /// 1-based inclusive line range of the inline HTML comment in the source file.
    public let lineRange: ClosedRange<Int>
    /// Nearest preceding top-level block ID, or `nil` if the comment appears before any block.
    public let blockID: String?
    public let text: String

    public init(id: String, lineRange: ClosedRange<Int>, blockID: String?, text: String) {
        self.id = id
        self.lineRange = lineRange
        self.blockID = blockID
        self.text = text
    }
}

public enum ReviewComments {
    private struct SourceLine {
        let number: Int
        let start: String.Index
        let contentEnd: String.Index
        let end: String.Index
        let content: String
        let ending: String
    }

    /// Returns `true` when `rawHTML` is a single standalone `<!-- soda: ... -->` or
    /// `<!-- soda\n...\n-->` comment. Ordinary HTML comments such as `<!-- TODO -->` return `false`.
    public static func isSodaComment(_ rawHTML: String) -> Bool {
        let trimmed = rawHTML.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("<!--") else { return false }
        let afterOpen = trimmed.dropFirst(4)
        guard afterOpen.hasSuffix("-->") else { return false }
        let inner = afterOpen.dropLast(3)
        guard !inner.contains("-->") else { return false }
        return parseInnerBody(inner) != nil
    }

    /// Scans `source` for standalone `<!-- soda: ... -->` comments outside fenced code blocks,
    /// associating each with the nearest preceding top-level block in `sourceLines`.
    public static func extract(
        from source: String,
        sourceLines: [String: ClosedRange<Int>]
    ) -> [ReviewComment] {
        guard source.contains("<!--") else { return [] }
        let lines = splitLines(in: source)
        guard !lines.isEmpty else { return [] }

        let sortedBlocks = sourceLines.sorted { lhs, rhs in
            if lhs.value.upperBound != rhs.value.upperBound {
                return lhs.value.upperBound < rhs.value.upperBound
            }
            if lhs.value.lowerBound != rhs.value.lowerBound {
                return lhs.value.lowerBound < rhs.value.lowerBound
            }
            return lhs.key < rhs.key
        }
        var blockCursor = 0
        func nearestBlockID(before lineNumber: Int) -> String? {
            while blockCursor < sortedBlocks.count, sortedBlocks[blockCursor].value.upperBound < lineNumber {
                blockCursor += 1
            }
            return blockCursor > 0 ? sortedBlocks[blockCursor - 1].key : nil
        }

        var results: [ReviewComment] = []
        var fence: (char: Character, count: Int)?
        var index = 0

        while index < lines.count {
            let line = lines[index]
            if let activeFence = fence {
                if isFenceClose(line.content, char: activeFence.char, minCount: activeFence.count) {
                    fence = nil
                }
                index += 1
                continue
            }

            if let opened = parseFenceOpen(line.content) {
                fence = opened
                index += 1
                continue
            }

            let trimmed = line.content.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("<!--") else {
                index += 1
                continue
            }

            let afterOpen = trimmed.dropFirst(4)
            if let closeRange = afterOpen.range(of: "-->") {
                let trailing = afterOpen[closeRange.upperBound...]
                if trailing.trimmingCharacters(in: .whitespaces).isEmpty,
                   let body = parseInnerBody(afterOpen[..<closeRange.lowerBound]) {
                    let lineRange = line.number...line.number
                    let blockID = nearestBlockID(before: line.number)
                    results.append(
                        ReviewComment(
                            id: "soda-\(line.number)-\(line.number)",
                            lineRange: lineRange,
                            blockID: blockID,
                            text: body
                        )
                    )
                }
                index += 1
                continue
            }

            // Multi-line HTML comment: advance to the closing line even if it is not a Soda comment
            // so a nested `<!-- soda: ... -->` inside a normal HTML comment is ignored.
            var endIndex = index + 1
            var foundClose = false
            while endIndex < lines.count {
                if lines[endIndex].content.contains("-->") {
                    foundClose = true
                    break
                }
                endIndex += 1
            }
            guard foundClose else { break }

            let closingLine = lines[endIndex].content
            if let closeRange = closingLine.range(of: "-->") {
                let trailing = closingLine[closeRange.upperBound...]
                if trailing.trimmingCharacters(in: .whitespaces).isEmpty {
                    var innerParts: [String] = [String(afterOpen)]
                    if endIndex > index + 1 {
                        for middle in (index + 1)..<endIndex {
                            innerParts.append(lines[middle].content)
                        }
                    }
                    innerParts.append(String(closingLine[..<closeRange.lowerBound]))
                    let joined = innerParts.joined(separator: "\n")
                    if let body = parseInnerBody(joined[...]) {
                        let startLine = lines[index].number
                        let endLine = lines[endIndex].number
                        let blockID = nearestBlockID(before: startLine)
                        results.append(
                            ReviewComment(
                                id: "soda-\(startLine)-\(endLine)",
                                lineRange: startLine...endLine,
                                blockID: blockID,
                                text: body
                            )
                        )
                    }
                }
            }
            index = endIndex + 1
        }

        return results
    }

    /// Inserts a sanitized single-line `<!-- soda: ... -->` comment immediately after 1-based `line`,
    /// preserving the file's line ending style (`\n` or `\r\n`).
    public static func insert(comment text: String, afterLine line: Int, in source: String) -> String? {
        guard line >= 1, let formatted = formatComment(text) else { return nil }
        let lines = splitLines(in: source)
        guard line <= lines.count else { return nil }

        let target = lines[line - 1]
        let ending = target.ending.isEmpty
            ? (lines.first(where: { !$0.ending.isEmpty })?.ending ?? "\n")
            : target.ending

        var updated = source
        let insertion = target.ending.isEmpty ? (ending + formatted) : (formatted + ending)
        updated.replaceSubrange(target.end..<target.end, with: insertion)
        return updated
    }

    /// Replaces `comment`'s line range with a sanitized single-line `<!-- soda: ... -->` comment.
    /// Returns `nil` if the range is out of bounds or no longer contains that exact Soda comment.
    public static func update(comment: ReviewComment, newText: String, in source: String) -> String? {
        guard comment.lineRange.lowerBound >= 1, let formatted = formatComment(newText) else { return nil }
        let lines = splitLines(in: source)
        guard matches(comment, in: lines, source: source) else { return nil }

        let first = lines[comment.lineRange.lowerBound - 1]
        let last = lines[comment.lineRange.upperBound - 1]
        var updated = source
        updated.replaceSubrange(first.start..<last.end, with: formatted + last.ending)
        return updated
    }

    /// Removes `comment`'s line range cleanly, preserving surrounding line endings.
    /// Returns `nil` if the range is out of bounds or no longer contains that exact Soda comment.
    public static func remove(comment: ReviewComment, in source: String) -> String? {
        guard comment.lineRange.lowerBound >= 1 else { return nil }
        let lines = splitLines(in: source)
        guard matches(comment, in: lines, source: source) else { return nil }

        var updated = source
        applyRemoval(range: comment.lineRange, lines: lines, to: &updated)
        return updated
    }

    /// Removes all Soda review comments from bottom to top in a single split pass,
    /// leaving unrelated HTML comments intact.
    public static func removeAll(in source: String, sourceLines: [String: ClosedRange<Int>]) -> String {
        let comments = extract(from: source, sourceLines: sourceLines)
        guard !comments.isEmpty else { return source }
        let lines = splitLines(in: source)
        var updated = source
        for comment in comments.reversed() {
            applyRemoval(range: comment.lineRange, lines: lines, to: &updated)
        }
        return updated
    }

    private static func matches(_ comment: ReviewComment, in lines: [SourceLine], source: String) -> Bool {
        guard comment.lineRange.lowerBound >= 1, comment.lineRange.upperBound <= lines.count else { return false }
        let first = lines[comment.lineRange.lowerBound - 1]
        let last = lines[comment.lineRange.upperBound - 1]
        let slice = String(source[first.start..<last.contentEnd])
        let trimmed = slice.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("<!--") else { return false }
        let afterOpen = trimmed.dropFirst(4)
        guard afterOpen.hasSuffix("-->") else { return false }
        let inner = afterOpen.dropLast(3)
        guard !inner.contains("-->") else { return false }
        return parseInnerBody(inner) == comment.text
    }

    private static func applyRemoval(range: ClosedRange<Int>, lines: [SourceLine], to updated: inout String) {
        let first = lines[range.lowerBound - 1]
        let last = lines[range.upperBound - 1]
        let removalStart: String.Index
        if last.ending.isEmpty && range.lowerBound > 1 {
            // Drop the preceding line's newline so removing a final comment without trailing newline round-trips.
            removalStart = lines[range.lowerBound - 2].contentEnd
        } else {
            removalStart = first.start
        }
        updated.replaceSubrange(removalStart..<last.end, with: "")
    }

    private static func formatComment(_ text: String) -> String? {
        let normalized = text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: " ")
            .replacingOccurrences(of: "-->", with: "--&gt;")
        guard !normalized.isEmpty else { return nil }
        return "<!-- soda: \(normalized) -->"
    }

    private static func parseInnerBody(_ raw: Substring) -> String? {
        let trimmed = raw.drop(while: { $0 == " " || $0 == "\t" })
        guard trimmed.hasPrefix("soda") else { return nil }
        let after = trimmed.dropFirst(4)
        guard let first = after.first else { return nil }
        let payload: Substring
        if first == ":" {
            payload = after.dropFirst()
        } else if first.isNewline {
            payload = after
        } else {
            return nil
        }
        return payload
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func splitLines(in source: String) -> [SourceLine] {
        // Slice on unicodeScalars so \r\n (one Character) is handled cleanly.
        let scalars = source.unicodeScalars
        var result: [SourceLine] = []
        var number = 1
        var lineStart = scalars.startIndex

        while lineStart < scalars.endIndex {
            if let newline = scalars[lineStart...].firstIndex(of: "\n") {
                let hasCR = newline > lineStart && scalars[scalars.index(before: newline)] == "\r"
                let contentEnd = hasCR ? scalars.index(before: newline) : newline
                let ending = hasCR ? "\r\n" : "\n"
                let nextStart = scalars.index(after: newline)
                result.append(
                    SourceLine(
                        number: number,
                        start: lineStart,
                        contentEnd: contentEnd,
                        end: nextStart,
                        content: String(scalars[lineStart..<contentEnd]),
                        ending: ending
                    )
                )
                lineStart = nextStart
                number += 1
            } else {
                result.append(
                    SourceLine(
                        number: number,
                        start: lineStart,
                        contentEnd: scalars.endIndex,
                        end: scalars.endIndex,
                        content: String(scalars[lineStart..<scalars.endIndex]),
                        ending: ""
                    )
                )
                break
            }
        }
        return result
    }

    private static func dropUpToThreeSpaces(_ line: String) -> Substring {
        var index = line.startIndex
        var count = 0
        while index < line.endIndex, count < 3, line[index] == " " {
            index = line.index(after: index)
            count += 1
        }
        return line[index...]
    }

    private static func parseFenceOpen(_ line: String) -> (char: Character, count: Int)? {
        let stripped = dropUpToThreeSpaces(line)
        guard let first = stripped.first, first == "`" || first == "~" else { return nil }
        let count = stripped.prefix(while: { $0 == first }).count
        guard count >= 3 else { return nil }
        if first == "`", stripped.dropFirst(count).contains("`") {
            return nil
        }
        return (first, count)
    }

    private static func isFenceClose(_ line: String, char: Character, minCount: Int) -> Bool {
        let stripped = dropUpToThreeSpaces(line)
        let count = stripped.prefix(while: { $0 == char }).count
        guard count >= minCount else { return false }
        return stripped.dropFirst(count).allSatisfy { $0 == " " || $0 == "\t" }
    }
}

public enum ReviewFeedback {
    private static let maxExcerptLength = 200

    /// Formats all review comments with file metadata and quoted block excerpts for pasting into an agent.
    public static func format(
        fileName: String,
        path: String,
        comments: [ReviewComment],
        sourceLines: [String: ClosedRange<Int>],
        source: String
    ) -> String {
        guard !comments.isEmpty else { return "" }

        let rawLines = source
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)

        let header = path.isEmpty
            ? "Review comments for `\(fileName)`:"
            : "Review comments for `\(fileName)` (\(path)):"

        var entries: [String] = []
        for (offset, comment) in comments.enumerated() {
            let number = offset + 1
            if let blockID = comment.blockID,
               let range = sourceLines[blockID],
               let excerpt = makeExcerpt(for: range, in: rawLines) {
                let location = range.lowerBound == range.upperBound
                    ? "Line \(range.lowerBound)"
                    : "Lines \(range.lowerBound)–\(range.upperBound)"
                entries.append("\(number). \(location):\n   > \(excerpt)\n   \(comment.text)")
            } else {
                entries.append("\(number). (document top):\n   \(comment.text)")
            }
        }

        return header + "\n\n" + entries.joined(separator: "\n\n")
    }

    private static func makeExcerpt(for range: ClosedRange<Int>, in lines: [String]) -> String? {
        guard range.lowerBound >= 1, range.lowerBound <= lines.count else { return nil }
        let start = range.lowerBound - 1
        let end = min(range.upperBound - 1, lines.count - 1)
        let joined = lines[start...end]
            .joined(separator: " ")
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
        guard !joined.isEmpty else { return nil }
        if joined.count <= maxExcerptLength {
            return joined
        }
        return String(joined.prefix(maxExcerptLength - 1)) + "…"
    }
}
