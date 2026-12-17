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
                .tracking(reader.typography.bodyTracking)
                .lineHeight(.multiple(factor: reader.typography.bodyLineHeight))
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

        case .image(_, let source, let alt):
            MarkdownImageView(source: source, alt: alt)
        }
    }

    @ViewBuilder
    private func headingView(id: String, level: Int, content: AttributedString) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            InlineText(content, runID: id, fontSize: reader.typography.headingSize(level: level, scale: fontScale))
                .font(reader.typography.headingFont(level: level, scale: fontScale))
                .tracking(reader.typography.headingTracking(level: level))
                .lineHeight(.multiple(factor: reader.typography.headingLineHeight(level: level)))
                .foregroundStyle(palette.text.color)
                .fixedSize(horizontal: false, vertical: true)
            if level == 1 || level == 2 {
                Rectangle()
                    .fill(palette.border.color)
                    .frame(height: 1)
            }
        }
        .accessibilityAddTraits(.isHeader)
        .accessibilityHeading(headingLevel(for: level))
    }

    private func headingLevel(for level: Int) -> AccessibilityHeadingLevel {
        switch level {
        case 1: .h1
        case 2: .h2
        case 3: .h3
        case 4: .h4
        case 5: .h5
        case 6: .h6
        default: .unspecified
        }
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
            .foregroundStyle(palette.text.color)
        }
        .padding(.vertical, 2)
    }
}
