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
        let palette: ThemePalette
        let syntaxPalette: SyntaxPalette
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
        .task(id: HighlightKey(
            language: language,
            theme: reader.theme,
            scheme: reader.scheme,
            palette: palette,
            syntaxPalette: syntax,
            code: code
        )) {
            let code = self.code
            let language = self.language
            let isDiff = self.isDiff
            let syntax = self.syntax
            let palette = self.palette
            let result = await highlightOffMain(
                code: code,
                language: language,
                isDiff: isDiff,
                syntax: syntax,
                palette: palette
            )
            guard !Task.isCancelled else { return }
            switch result {
            case .diff(let tokens):
                cachedDiffTokens = tokens
            case .attributed(let attributed):
                cachedHighlight = attributed
            }
        }
    }

    private enum HighlightResult: Sendable {
        case diff([SyntaxToken])
        case attributed(AttributedString)
    }

    nonisolated private func highlightOffMain(
        code: String,
        language: String?,
        isDiff: Bool,
        syntax: SyntaxPalette,
        palette: ThemePalette
    ) async -> HighlightResult {
        let worker = Task.detached(priority: .userInitiated) { () -> HighlightResult in
            let tokens = SyntaxHighlighter.highlight(code, language: language)
            if isDiff { return .diff(tokens) }
            return .attributed(Self.buildAttributedString(from: tokens, syntax: syntax, palette: palette))
        }
        return await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    private var diffBody: some View {
        let tokens = cachedDiffTokens ?? [SyntaxToken(text: code, kind: .plain)]
        let font = reader.typography.codeFont(scale: fontScale)
        let lineHeight = reader.typography.codeLineHeight
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(tokens.enumerated()), id: \.offset) { offset, token in
                let display = token.text.hasSuffix("\n") ? String(token.text.dropLast()) : token.text
                let lineText = AttributedString(display.isEmpty ? " " : display)
                Text(reader.highlight(lineText, "\(blockID)/L\(offset)"))
                    .font(font)
                    .lineHeight(.multiple(factor: lineHeight))
                    .foregroundStyle(syntax.color(for: token.kind, palette: palette).color)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 1.5)
                    .background(syntax.diffBackground(for: token.kind)?.color ?? Color.clear)
            }
        }
        .padding(.vertical, 8)
    }

    nonisolated private static func buildAttributedString(
        from tokens: [SyntaxToken],
        syntax: SyntaxPalette,
        palette: ThemePalette
    ) -> AttributedString {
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
