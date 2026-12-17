import Foundation
import Markdown

public struct OutlineHeading: Identifiable, Hashable, Sendable {
    public let id: String
    public let level: Int
    public let title: String

    public init(id: String, level: Int, title: String) {
        self.id = id
        self.level = level
        self.title = title
    }
}

public enum ColumnAlignment: Sendable, Equatable {
    case leading
    case center
    case trailing
}

public struct TaskCheckbox: Sendable, Equatable {
    public let isChecked: Bool
    /// 1-based source line in the original Markdown file.
    public let sourceLine: Int

    public init(isChecked: Bool, sourceLine: Int) {
        self.isChecked = isChecked
        self.sourceLine = sourceLine
    }
}

public struct MarkdownListItem: Identifiable, Sendable, Equatable {
    public let id: String
    public let checkbox: TaskCheckbox?
    public let blocks: [MarkdownBlock]

    public init(id: String, checkbox: TaskCheckbox?, blocks: [MarkdownBlock]) {
        self.id = id
        self.checkbox = checkbox
        self.blocks = blocks
    }
}

public indirect enum MarkdownBlock: Identifiable, Sendable, Equatable {
    case heading(id: String, level: Int, content: AttributedString, plainText: String)
    case paragraph(id: String, content: AttributedString)
    case codeBlock(id: String, language: String?, code: String)
    case blockQuote(id: String, blocks: [MarkdownBlock])
    case callout(id: String, kind: CalloutKind, blocks: [MarkdownBlock])
    case list(id: String, ordered: Bool, startIndex: Int, items: [MarkdownListItem])
    case table(id: String, headers: [AttributedString], alignments: [ColumnAlignment], rows: [[AttributedString]])
    case thematicBreak(id: String)
    case image(id: String, source: String, alt: String)

    public var id: String {
        switch self {
        case .heading(let id, _, _, _),
             .paragraph(let id, _),
             .codeBlock(let id, _, _),
             .blockQuote(let id, _),
             .callout(let id, _, _),
             .list(let id, _, _, _),
             .table(let id, _, _, _),
             .thematicBreak(let id),
             .image(let id, _, _):
            return id
        }
    }

    public var plainText: String {
        switch self {
        case .heading(_, _, _, let plain):
            plain
        case .paragraph(_, let content):
            String(content.characters)
        case .codeBlock(_, _, let code):
            code
        case .blockQuote(_, let blocks), .callout(_, _, let blocks):
            blocks.map(\.plainText).joined(separator: "\n")
        case .list(_, _, _, let items):
            items.map { $0.blocks.map(\.plainText).joined(separator: "\n") }.joined(separator: "\n")
        case .table(_, let headers, _, let rows):
            ([headers] + rows)
                .map { $0.map { String($0.characters) }.joined(separator: "\t") }
                .joined(separator: "\n")
        case .thematicBreak:
            ""
        case .image(_, _, let alt):
            alt
        }
    }
}

public struct ParsedMarkdown: Sendable, Equatable {
    public let blocks: [MarkdownBlock]
    public let outline: [OutlineHeading]
    public let frontmatter: Frontmatter?
    /// Maps top-level block IDs to their 1-based line ranges in the parsed body.
    public let sourceLines: [String: ClosedRange<Int>]

    public init(
        blocks: [MarkdownBlock],
        outline: [OutlineHeading],
        frontmatter: Frontmatter? = nil,
        sourceLines: [String: ClosedRange<Int>] = [:]
    ) {
        self.blocks = blocks
        self.outline = outline
        self.frontmatter = frontmatter
        self.sourceLines = sourceLines
    }

    public static func parse(_ source: String) -> ParsedMarkdown {
        let (frontmatter, body) = Frontmatter.split(source)
        let document = Document(parsing: body)
        var builder = BlockBuilder(source: body)
        let blocks = builder.convertChildren(of: document, parentID: nil)
        return ParsedMarkdown(
            blocks: blocks,
            outline: builder.outline,
            frontmatter: frontmatter,
            sourceLines: builder.sourceLines
        )
    }
}

private struct BlockBuilder {
    private static let linkAllowedCharacters = CharacterSet.urlPathAllowed.union(CharacterSet(charactersIn: "#?"))

    let lines: [Substring]
    var outline: [OutlineHeading] = []
    var sourceLines: [String: ClosedRange<Int>] = [:]
    private var topLevelCounts: [String: Int] = [:]
    private var slugCounts: [String: Int] = [:]

    init(source: String) {
        self.lines = source.split(separator: "\n", omittingEmptySubsequences: false)
    }

    private func lineRange(for node: any Markup) -> ClosedRange<Int>? {
        guard let range = node.range else { return nil }
        let lower = max(1, range.lowerBound.line)
        let upper = max(lower, range.upperBound.line)
        return lower...upper
    }

    private func sourceHashHex(for node: any Markup) -> String {
        if let range = lineRange(for: node), !lines.isEmpty {
            let start = min(range.lowerBound - 1, lines.count - 1)
            let end = min(range.upperBound - 1, lines.count - 1)
            return StableHash.fnv1a64Hex(lines: lines[start...end])
        }
        return StableHash.fnv1a64Hex(node.format())
    }

    private mutating func makeBlockID(
        kind: String,
        node: any Markup,
        parentID: String?,
        childIndex: Int
    ) -> String {
        if let parentID {
            return "\(parentID)/\(childIndex)"
        }
        let base = "\(kind)-\(sourceHashHex(for: node))"
        let count = topLevelCounts[base, default: 0] + 1
        topLevelCounts[base] = count
        let id = count == 1 ? base : "\(base)~\(count)"
        if let range = lineRange(for: node) {
            sourceLines[id] = range
        }
        return id
    }

    private mutating func makeHeadingSlug(_ text: String) -> String {
        let base = text
            .lowercased()
            .unicodeScalars
            .map { CharacterSet.alphanumerics.contains($0) ? Character($0) : "-" }
        let collapsed = String(base)
            .split(separator: "-")
            .joined(separator: "-")
        let slug = collapsed.isEmpty ? "heading" : collapsed
        let count = slugCounts[slug, default: 0]
        slugCounts[slug] = count + 1
        return count == 0 ? slug : "\(slug)-\(count)"
    }

    mutating func convertChildren(of markup: any Markup, parentID: String?) -> [MarkdownBlock] {
        var result: [MarkdownBlock] = []
        var childIndex = 0
        for child in markup.children {
            let converted = convertBlock(child, parentID: parentID, childIndex: &childIndex)
            result.append(contentsOf: converted)
        }
        return result
    }

    private mutating func convertBlock(
        _ node: any Markup,
        parentID: String?,
        childIndex: inout Int
    ) -> [MarkdownBlock] {
        let currentIndex = childIndex
        switch node {
        case let heading as Heading:
            let plain = plainText(of: heading).trimmingCharacters(in: .whitespacesAndNewlines)
            let id = makeHeadingSlug(plain)
            if parentID == nil, let range = lineRange(for: heading) {
                sourceLines[id] = range
            }
            outline.append(OutlineHeading(id: id, level: heading.level, title: plain))
            childIndex += 1
            return [.heading(id: id, level: heading.level, content: buildInline(from: heading), plainText: plain)]

        case let paragraph as Paragraph:
            // Render a standalone image paragraph as an image block rather than inline alt text.
            var childCount = 0
            var soleImage: Markdown.Image?
            var allText = true
            var checkedFirstNonEmpty = false
            var sawEmbedStart = false
            var sawEmbedEnd = false
            for child in paragraph.children {
                childCount += 1
                if childCount == 1, let image = child as? Markdown.Image {
                    soleImage = image
                } else {
                    soleImage = nil
                }
                if let text = child as? Markdown.Text {
                    if !checkedFirstNonEmpty {
                        let stripped = text.string.drop(while: \.isWhitespace)
                        if !stripped.isEmpty {
                            checkedFirstNonEmpty = true
                            sawEmbedStart = stripped.hasPrefix("![[")
                        }
                    }
                    let trimmedEnd = text.string.reversed().drop(while: \.isWhitespace)
                    if !trimmedEnd.isEmpty {
                        sawEmbedEnd = trimmedEnd.starts(with: "]]")
                    }
                } else {
                    allText = false
                }
            }
            if childCount == 1, let image = soleImage, let src = image.source {
                let id = makeBlockID(kind: "img", node: paragraph, parentID: parentID, childIndex: currentIndex)
                childIndex += 1
                return [.image(id: id, source: src, alt: plainText(of: image))]
            }
            if childCount > 0, allText, sawEmbedStart, sawEmbedEnd {
                var raw = ""
                for child in paragraph.children {
                    if let text = child as? Markdown.Text { raw += text.string }
                }
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                let tokens = WikiLinkParser.parseTokens(in: trimmed)
                if tokens.count == 1, case .link(let wiki) = tokens[0], wiki.isImageEmbed {
                    let id = makeBlockID(kind: "img", node: paragraph, parentID: parentID, childIndex: currentIndex)
                    childIndex += 1
                    return [.image(id: id, source: wiki.target, alt: wiki.alias ?? "")]
                }
            }
            let id = makeBlockID(kind: "p", node: paragraph, parentID: parentID, childIndex: currentIndex)
            childIndex += 1
            return [.paragraph(id: id, content: buildInline(from: paragraph))]

        case let codeBlock as CodeBlock:
            let trimmed = codeBlock.code.hasSuffix("\n")
                ? String(codeBlock.code.dropLast())
                : codeBlock.code
            let lang = codeBlock.language?.trimmingCharacters(in: .whitespacesAndNewlines)
            let id = makeBlockID(kind: "code", node: codeBlock, parentID: parentID, childIndex: currentIndex)
            childIndex += 1
            return [.codeBlock(id: id, language: (lang?.isEmpty == false) ? lang : nil, code: trimmed)]

        case let quote as BlockQuote:
            let id = makeBlockID(kind: "quote", node: quote, parentID: parentID, childIndex: currentIndex)
            let children = convertChildren(of: quote, parentID: id)
            childIndex += 1
            if let (kind, remaining) = Callout.extract(from: children) {
                return [.callout(id: id, kind: kind, blocks: remaining)]
            }
            return [.blockQuote(id: id, blocks: children)]

        case let list as UnorderedList:
            let id = makeBlockID(kind: "ul", node: list, parentID: parentID, childIndex: currentIndex)
            let items = convertListItems(list.listItems, parentID: id)
            childIndex += 1
            return [.list(id: id, ordered: false, startIndex: 1, items: items)]

        case let list as OrderedList:
            let id = makeBlockID(kind: "ol", node: list, parentID: parentID, childIndex: currentIndex)
            let items = convertListItems(list.listItems, parentID: id)
            childIndex += 1
            return [.list(id: id, ordered: true, startIndex: Int(list.startIndex), items: items)]

        case let table as Table:
            let headers = Array(table.head.cells).map { buildInline(from: $0) }
            let alignments: [ColumnAlignment] = table.columnAlignments.map { alignment in
                switch alignment {
                case .center: .center
                case .right: .trailing
                case .left, .none: .leading
                }
            }
            let rows = Array(table.body.rows).map { row in
                Array(row.cells).map { buildInline(from: $0) }
            }
            let id = makeBlockID(kind: "table", node: table, parentID: parentID, childIndex: currentIndex)
            childIndex += 1
            return [.table(id: id, headers: headers, alignments: alignments, rows: rows)]

        case is ThematicBreak:
            let id = makeBlockID(kind: "hr", node: node, parentID: parentID, childIndex: currentIndex)
            childIndex += 1
            return [.thematicBreak(id: id)]

        case let html as HTMLBlock:
            let text = html.rawHTML.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, !ReviewComments.isSodaComment(text) else { return [] }
            let id = makeBlockID(kind: "html", node: html, parentID: parentID, childIndex: currentIndex)
            childIndex += 1
            return [.codeBlock(id: id, language: "html", code: text)]

        default:
            var result: [MarkdownBlock] = []
            for child in node.children {
                result.append(contentsOf: convertBlock(child, parentID: parentID, childIndex: &childIndex))
            }
            return result
        }
    }

    private mutating func convertListItems(
        _ listItems: LazyMapSequence<MarkupChildren, ListItem>,
        parentID: String
    ) -> [MarkdownListItem] {
        var result: [MarkdownListItem] = []
        for (index, item) in listItems.enumerated() {
            let itemID = "\(parentID)/\(index)"
            let checkbox: TaskCheckbox?
            if let state = item.checkbox, let line = item.range?.lowerBound.line {
                checkbox = TaskCheckbox(isChecked: state == .checked, sourceLine: line)
            } else {
                checkbox = nil
            }
            result.append(
                MarkdownListItem(
                    id: itemID,
                    checkbox: checkbox,
                    blocks: convertChildren(of: item, parentID: itemID)
                )
            )
        }
        return result
    }

    private func buildInline(from markup: any Markup) -> AttributedString {
        var output = AttributedString()
        for child in markup.children {
            appendInline(child, intents: [], link: nil, into: &output)
        }
        return output
    }

    private func parseLinkURL(_ destination: String) -> URL? {
        if let url = URL(string: destination) {
            return url
        }
        return destination
            .addingPercentEncoding(withAllowedCharacters: Self.linkAllowedCharacters)
            .flatMap(URL.init(string:))
    }

    private func appendInline(
        _ node: any Markup,
        intents: InlinePresentationIntent,
        link: URL?,
        into output: inout AttributedString
    ) {
        switch node {
        case let text as Markdown.Text:
            for token in WikiLinkParser.parseTokens(in: text.string) {
                switch token {
                case .text(let chunk):
                    output.append(makeSegment(chunk, intents: intents, link: link))
                case .link(let wiki):
                    let url = link ?? WikiLinkParser.url(for: wiki)
                    output.append(makeSegment(wiki.displayText, intents: intents, link: url))
                }
            }

        case is SoftBreak:
            output.append(makeSegment(" ", intents: intents, link: link))

        case is LineBreak:
            output.append(makeSegment("\n", intents: intents, link: link))

        case let code as InlineCode:
            output.append(makeSegment(code.code, intents: intents.union(.code), link: link))

        case let strong as Strong:
            for child in strong.children {
                appendInline(child, intents: intents.union(.stronglyEmphasized), link: link, into: &output)
            }

        case let emphasis as Emphasis:
            for child in emphasis.children {
                appendInline(child, intents: intents.union(.emphasized), link: link, into: &output)
            }

        case let strike as Strikethrough:
            for child in strike.children {
                appendInline(child, intents: intents.union(.strikethrough), link: link, into: &output)
            }

        case let mdLink as Markdown.Link:
            let resolvedURL = mdLink.destination.flatMap { parseLinkURL($0) }
            for child in mdLink.children {
                appendInline(child, intents: intents, link: resolvedURL ?? link, into: &output)
            }

        case let image as Markdown.Image:
            let alt = plainText(of: image)
            let label = alt.isEmpty ? (image.source ?? "image") : alt
            output.append(makeSegment("[\(label)]", intents: intents.union(.emphasized), link: link))

        case let html as InlineHTML:
            output.append(makeSegment(html.rawHTML, intents: intents.union(.code), link: link))

        default:
            for child in node.children {
                appendInline(child, intents: intents, link: link, into: &output)
            }
        }
    }

    private func makeSegment(
        _ string: String,
        intents: InlinePresentationIntent,
        link: URL?
    ) -> AttributedString {
        var segment = AttributedString(string)
        if !intents.isEmpty {
            segment.inlinePresentationIntent = intents
        }
        if let link {
            segment.link = link
        }
        return segment
    }

    private func plainText(of markup: any Markup) -> String {
        var result = ""
        for child in markup.children {
            if let text = child as? Markdown.Text {
                result += text.string
            } else if let code = child as? InlineCode {
                result += code.code
            } else if child is SoftBreak || child is LineBreak {
                result += " "
            } else {
                result += plainText(of: child)
            }
        }
        return result
    }
}
