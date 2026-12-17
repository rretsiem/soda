import SodaCore
import SwiftUI

public struct MarkdownDocumentView<Chrome: ViewModifier>: View {
    public let parsed: ParsedMarkdown
    public let chrome: (MarkdownBlock) -> Chrome

    @Environment(\.reader) private var reader

    public init(
        parsed: ParsedMarkdown,
        chrome: @escaping (MarkdownBlock) -> Chrome
    ) {
        self.parsed = parsed
        self.chrome = chrome
    }

    public var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            if let frontmatter = parsed.frontmatter {
                FrontmatterCard(frontmatter: frontmatter)
                    .padding(.bottom, reader.typography.frontmatterBottomSpacing(scale: reader.fontScale))
            }
            ForEach(parsed.blocks) { block in
                let spacing = reader.typography.blockSpacing(for: block, scale: reader.fontScale)
                BlockView(block: block)
                    .modifier(chrome(block))
                    .padding(.top, spacing.top)
                    .padding(.bottom, spacing.bottom)
                    .id(block.id)
            }
        }
        .scrollTargetLayout()
        .textSelection(.enabled)
        .foregroundStyle(reader.palette.text.color)
        .tint(reader.palette.accent.color)
    }
}

extension MarkdownDocumentView where Chrome == EmptyModifier {
    public init(parsed: ParsedMarkdown) {
        self.parsed = parsed
        self.chrome = { _ in EmptyModifier() }
    }
}
