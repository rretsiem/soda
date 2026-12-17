import SodaCore
import SwiftUI

struct BlockView: View {
    let block: MarkdownBlock

    @Environment(\.reader) private var reader

    private var palette: ThemePalette { reader.palette }
    private var fontScale: Double { reader.fontScale }

    var body: some View {
        switch block {
        case .heading(let id, let level, let content, _):
            headingView(id: id, level: level, content: content)

        case .paragraph(let id, let content):
            InlineText(content, runID: id)
                .font(reader.typography.bodyFont(scale: fontScale))
                .lineSpacing(reader.typography.bodyLineSpacing(scale: fontScale))
                .fixedSize(horizontal: false, vertical: true)

        case .codeBlock(let id, let language, let code):
            if language?.lowercased() == "mermaid", reader.mermaidEnabled {
                MermaidBlockView(source: code)
            } else {
                CodeBlockView(blockID: id, language: language, code: code)
            }

        case .blockQuote(_, let children):
            blockQuoteView(children: children)

        case .callout(_, let kind, let children):
            CalloutView(kind: kind, blocks: children)

        case .list(_, let ordered, let startIndex, let items):
            VStack(alignment: .leading, spacing: 8 * fontScale) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    ListItemView(
                        item: item,
                        marker: ordered ? "\(startIndex + index)." : "•"
                    )
                }
            }

        case .table(let id, let headers, let alignments, let rows):
            TableBlockView(
                blockID: id,
                headers: headers,
                alignments: alignments,
                rows: rows
            )

        case .thematicBreak:
            Rectangle()
                .fill(palette.border.color)
                .frame(height: 1)
                .padding(.vertical, 10)

        case .image(_, let source, let alt):
            MarkdownImageView(source: source, alt: alt)
        }
    }

    @ViewBuilder
    private func headingView(id: String, level: Int, content: AttributedString) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            InlineText(content, runID: id)
                .font(reader.typography.headingFont(level: level, scale: fontScale))
                .foregroundStyle(level == 6 ? palette.secondaryText.color : palette.text.color)
                .fixedSize(horizontal: false, vertical: true)
            if level == 1 || level == 2 {
                Rectangle()
                    .fill(palette.border.color)
                    .frame(height: 1)
            }
        }
        .padding(.top, reader.typography.headingTopPadding(level: level))
    }

    @ViewBuilder
    private func blockQuoteView(children: [MarkdownBlock]) -> some View {
        HStack(alignment: .top, spacing: 14) {
            RoundedRectangle(cornerRadius: 2)
                .fill(palette.accent.color.opacity(0.65))
                .frame(width: 3)
            VStack(alignment: .leading, spacing: 10 * fontScale) {
                ForEach(children) { child in
                    BlockView(block: child)
                }
            }
            .foregroundStyle(palette.secondaryText.color)
        }
        .padding(.vertical, 2)
    }
}
