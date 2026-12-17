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
        LazyVStack(alignment: .leading, spacing: 14 * reader.fontScale) {
            if let frontmatter = parsed.frontmatter {
                FrontmatterCard(frontmatter: frontmatter)
            }
            ForEach(parsed.blocks) { block in
                BlockView(block: block)
                    .modifier(chrome(block))
                    .id(block.id)
            }
        }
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
