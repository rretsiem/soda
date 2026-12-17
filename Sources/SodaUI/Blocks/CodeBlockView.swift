import SodaCore
import SwiftUI

struct CodeBlockView: View {
    let blockID: String
    let language: String?
    let code: String

    @Environment(\.reader) private var reader
    @State private var isHovering = false
    @State private var cachedHighlight: AttributedString?
    @State private var cachedDiffTokens: [SyntaxToken]?

    private struct HighlightKey: Equatable {
        let language: String?
        let theme: SodaTheme
        let scheme: SchemeKind
        let code: String
    }

    private var palette: ThemePalette { reader.palette }
    private var syntax: SyntaxPalette { reader.syntaxPalette }
    private var fontScale: Double { reader.fontScale }

    private var isDiff: Bool {
        let lang = language?.lowercased() ?? ""
        return lang == "diff" || lang == "patch"
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView(.horizontal, showsIndicators: true) {
                if isDiff {
                    diffBody
                } else {
                    Text(reader.highlight(cachedHighlight ?? AttributedString(code), blockID))
                        .font(reader.typography.codeFont(scale: fontScale))
                        .lineHeight(.multiple(factor: reader.typography.codeLineHeight))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(palette.codeBackground.color)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(palette.border.color, lineWidth: 1)
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 8))

            HStack(spacing: 8) {
                if let language {
                    Text(language)
                        .font(reader.typography.codeLanguageFont())
                        .foregroundStyle(palette.secondaryText.color)
                }
                HoverCopyButton(isVisible: isHovering, helpText: "Copy code") {
                    code
                }
            }
            .padding(8)
        }
        .onHover { isHovering = $0 }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(language.map { "Code, \($0)" } ?? "Code block")
        .task(id: HighlightKey(language: language, theme: reader.theme, scheme: reader.scheme, code: code)) {
            let code = self.code
            let language = self.language
            let tokens = await Task.detached(priority: .userInitiated) {
                SyntaxHighlighter.highlight(code, language: language)
            }.value
            guard !Task.isCancelled else { return }
            if isDiff {
                cachedDiffTokens = tokens
            } else {
                cachedHighlight = buildAttributedString(from: tokens)
            }
        }
    }

    private var diffBody: some View {
        let tokens = cachedDiffTokens ?? [SyntaxToken(text: code, kind: .plain)]
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { offset, token in
                let display = token.text.hasSuffix("\n") ? String(token.text.dropLast()) : token.text
                let lineText = AttributedString(display.isEmpty ? " " : display)
                Text(reader.highlight(lineText, "\(blockID)/L\(offset)"))
                    .font(reader.typography.codeFont(scale: fontScale))
                    .lineHeight(.multiple(factor: reader.typography.codeLineHeight))
                    .foregroundStyle(syntax.color(for: token.kind, palette: palette).color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 1.5)
                    .background(syntax.diffBackground(for: token.kind)?.color ?? Color.clear)
            }
        }
        .padding(.vertical, 8)
    }

    private func buildAttributedString(from tokens: [SyntaxToken]) -> AttributedString {
        var result = AttributedString()
        for token in tokens {
            var segment = AttributedString(token.text)
            if token.kind != .plain {
                segment.foregroundColor = syntax.color(for: token.kind, palette: palette).color
            }
            result.append(segment)
        }
        return result
    }
}
