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
             .list(let id, _, _, _),
             .table(let id, _, _, _),
             .thematicBreak(let id),
             .image(let id, _, _):
            return id
        }
    }
}

public struct ParsedMarkdown: Sendable, Equatable {
    public let blocks: [MarkdownBlock]
    public let outline: [OutlineHeading]

    public init(blocks: [MarkdownBlock], outline: [OutlineHeading]) {
        self.blocks = blocks
        self.outline = outline
    }

    public static func parse(_ source: String) -> ParsedMarkdown {
        let document = Document(parsing: source)
        var builder = BlockBuilder()
        let blocks = builder.convertChildren(of: document)
        return ParsedMarkdown(blocks: blocks, outline: builder.outline)
    }
}

private struct BlockBuilder {
    var outline: [OutlineHeading] = []
    private var nextID = 0
    private var slugCounts: [String: Int] = [:]

    private mutating func makeID(_ prefix: String) -> String {
        nextID += 1
        return "\(prefix)-\(nextID)"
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

    mutating func convertChildren(of markup: any Markup) -> [MarkdownBlock] {
        var result: [MarkdownBlock] = []
        for child in markup.children {
            result.append(contentsOf: convertBlock(child))
        }
        return result
    }

    private mutating func convertBlock(_ node: any Markup) -> [MarkdownBlock] {
        switch node {
        case let heading as Heading:
            let plain = plainText(of: heading).trimmingCharacters(in: .whitespacesAndNewlines)
            let id = makeHeadingSlug(plain)
            outline.append(OutlineHeading(id: id, level: heading.level, title: plain))
            return [.heading(id: id, level: heading.level, content: buildInline(from: heading), plainText: plain)]

        case let paragraph as Paragraph:
            // Render a standalone image paragraph as an image block rather than inline alt text.
            let children = Array(paragraph.children)
            if children.count == 1, let image = children[0] as? Markdown.Image, let src = image.source {
                return [.image(id: makeID("img"), source: src, alt: plainText(of: image))]
            }
            return [.paragraph(id: makeID("p"), content: buildInline(from: paragraph))]

        case let codeBlock as CodeBlock:
            let trimmed = codeBlock.code.hasSuffix("\n")
                ? String(codeBlock.code.dropLast())
                : codeBlock.code
            let lang = codeBlock.language?.trimmingCharacters(in: .whitespacesAndNewlines)
            return [.codeBlock(id: makeID("code"), language: (lang?.isEmpty == false) ? lang : nil, code: trimmed)]

        case let quote as BlockQuote:
            return [.blockQuote(id: makeID("quote"), blocks: convertChildren(of: quote))]

        case let list as UnorderedList:
            let items = convertListItems(list.listItems)
            return [.list(id: makeID("ul"), ordered: false, startIndex: 1, items: items)]

        case let list as OrderedList:
            let items = convertListItems(list.listItems)
            return [.list(id: makeID("ol"), ordered: true, startIndex: Int(list.startIndex), items: items)]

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
            return [.table(id: makeID("table"), headers: headers, alignments: alignments, rows: rows)]

        case is ThematicBreak:
            return [.thematicBreak(id: makeID("hr"))]

        case let html as HTMLBlock:
            let text = html.rawHTML.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return [] }
            return [.codeBlock(id: makeID("html"), language: "html", code: text)]

        default:
            return convertChildren(of: node)
        }
    }

    private mutating func convertListItems(_ listItems: LazyMapSequence<MarkupChildren, ListItem>) -> [MarkdownListItem] {
        var result: [MarkdownListItem] = []
        for item in listItems {
            let checkbox: TaskCheckbox?
            if let state = item.checkbox, let line = item.range?.lowerBound.line {
                checkbox = TaskCheckbox(isChecked: state == .checked, sourceLine: line)
            } else {
                checkbox = nil
            }
            result.append(
                MarkdownListItem(
                    id: makeID("li"),
                    checkbox: checkbox,
                    blocks: convertChildren(of: item)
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

    private func appendInline(
        _ node: any Markup,
        intents: InlinePresentationIntent,
        link: URL?,
        into output: inout AttributedString
    ) {
        switch node {
        case let text as Markdown.Text:
            output.append(makeSegment(text.string, intents: intents, link: link))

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
            let resolvedURL = mdLink.destination.flatMap { URL(string: $0) }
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
