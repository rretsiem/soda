import Foundation

public struct FindMatch: Sendable, Equatable, Hashable {
    public let blockID: String
    public let runID: String
    public let ordinalInRun: Int

    public init(blockID: String, runID: String, ordinalInRun: Int) {
        self.blockID = blockID
        self.runID = runID
        self.ordinalInRun = ordinalInRun
    }
}

public enum FindMatcher {
    public static func ranges(in text: String, query: String) -> [Range<String.Index>] {
        guard !query.isEmpty, !text.isEmpty else { return [] }
        var results: [Range<String.Index>] = []
        var searchStart = text.startIndex
        while searchStart < text.endIndex,
              let range = text.range(
                  of: query,
                  options: [.caseInsensitive, .diacriticInsensitive],
                  range: searchStart..<text.endIndex
              ) {
            if range.isEmpty {
                searchStart = text.index(after: range.upperBound)
                continue
            }
            results.append(range)
            searchStart = range.upperBound
        }
        return results
    }

    public static func matches(in blocks: [MarkdownBlock], query: String) -> [FindMatch] {
        guard !query.isEmpty else { return [] }
        var results: [FindMatch] = []
        collect(blocks: blocks, topLevelID: nil, query: query, into: &results)
        return results
    }

    private static func collect(
        blocks: [MarkdownBlock],
        topLevelID: String?,
        query: String,
        into results: inout [FindMatch]
    ) {
        for block in blocks {
            // MarkdownDocumentView attaches .id(...) only to top-level blocks, so nested matches scroll to their ancestor.
            let scrollBlockID = topLevelID ?? block.id
            switch block {
            case .heading(let id, _, let content, _), .paragraph(let id, let content):
                appendMatches(
                    in: String(content.characters),
                    blockID: scrollBlockID,
                    runID: id,
                    query: query,
                    into: &results
                )

            case .codeBlock(let id, let language, let code):
                let lang = language?.lowercased() ?? ""
                if lang == "mermaid" { continue }
                if lang == "diff" || lang == "patch" {
                    let scalars = code.unicodeScalars
                    var start = scalars.startIndex
                    var offset = 0
                    while start < scalars.endIndex {
                        let lineEnd = scalars[start...].firstIndex(of: "\n")
                        let displayEnd = lineEnd ?? scalars.endIndex
                        let lineText = start == displayEnd ? " " : String(scalars[start..<displayEnd])
                        appendMatches(
                            in: lineText,
                            blockID: scrollBlockID,
                            runID: "\(id)/L\(offset)",
                            query: query,
                            into: &results
                        )
                        start = lineEnd.map { scalars.index(after: $0) } ?? scalars.endIndex
                        offset += 1
                    }
                } else {
                    appendMatches(
                        in: code,
                        blockID: scrollBlockID,
                        runID: id,
                        query: query,
                        into: &results
                    )
                }

            case .blockQuote(_, let children), .callout(_, _, let children):
                collect(blocks: children, topLevelID: scrollBlockID, query: query, into: &results)

            case .list(_, _, _, let items):
                for item in items {
                    collect(blocks: item.blocks, topLevelID: scrollBlockID, query: query, into: &results)
                }

            case .table(let id, let headers, _, let rows):
                for (col, cell) in headers.enumerated() {
                    appendMatches(
                        in: String(cell.characters),
                        blockID: scrollBlockID,
                        runID: "\(id)/h/\(col)",
                        query: query,
                        into: &results
                    )
                }
                for (rowIndex, row) in rows.enumerated() {
                    for (col, cell) in row.enumerated() {
                        appendMatches(
                            in: String(cell.characters),
                            blockID: scrollBlockID,
                            runID: "\(id)/r\(rowIndex)/c\(col)",
                            query: query,
                            into: &results
                        )
                    }
                }

            case .thematicBreak, .image:
                break
            }
        }
    }

    private static func appendMatches(
        in text: String,
        blockID: String,
        runID: String,
        query: String,
        into results: inout [FindMatch]
    ) {
        guard !query.isEmpty, !text.isEmpty else { return }
        var searchStart = text.startIndex
        var ordinal = 0
        while searchStart < text.endIndex,
              let range = text.range(
                  of: query,
                  options: [.caseInsensitive, .diacriticInsensitive],
                  range: searchStart..<text.endIndex
              ) {
            if range.isEmpty {
                searchStart = text.index(after: range.upperBound)
                continue
            }
            results.append(FindMatch(blockID: blockID, runID: runID, ordinalInRun: ordinal))
            ordinal += 1
            searchStart = range.upperBound
        }
    }
}
