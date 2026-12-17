import SodaCore
import SodaUI
import SwiftUI

struct ReadingPane: View {
    let model: WindowModel
    let theme: SodaTheme
    let scheme: SchemeKind

    @AppStorage(AppSettings.fontStyle) private var fontStyleRaw: String = AppSettings.defaultFontStyle.rawValue
    @AppStorage(AppSettings.fontScale) private var fontScale: Double = FontScale.defaultValue
    @AppStorage(AppSettings.readingWidth) private var readingWidthRaw: String = AppSettings.defaultReadingWidth.rawValue
    @AppStorage(AppSettings.checkboxWriteBack) private var checkboxWriteBack: Bool = AppSettings.defaultCheckboxWriteBack

    private var fontStyle: SodaFontStyle {
        SodaFontStyle(rawValue: fontStyleRaw) ?? AppSettings.defaultFontStyle
    }

    private var readingWidth: ReadingWidth {
        ReadingWidth(rawValue: readingWidthRaw) ?? AppSettings.defaultReadingWidth
    }

    private var palette: ThemePalette {
        theme.palette(for: scheme)
    }

    private var syntaxPalette: SyntaxPalette {
        SyntaxPalette.palette(for: theme, scheme: scheme)
    }

    private var readerContext: ReaderContext {
        let query = model.find.query
        let highlightColor = syntaxPalette.findHighlight.color
        let session = model.session
        let onToggle: (@MainActor @Sendable (Int) -> Void)? = checkboxWriteBack
            ? { @MainActor @Sendable line in session.toggleCheckbox(atLine: line) }
            : nil
        return ReaderContext(
            theme: theme,
            scheme: scheme,
            palette: palette,
            syntaxPalette: syntaxPalette,
            typography: Typography(fontStyle: fontStyle),
            fontScale: fontScale,
            baseDirectory: session.baseDirectory,
            mermaidEnabled: true,
            onToggleCheckbox: onToggle,
            highlight: { input, _ in
                ReadingPane.highlightMatches(in: input, query: query, color: highlightColor)
            }
        )
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                if model.find.isPresented {
                    FindBar(find: model.find, palette: palette)
                }

                if let error = model.session.loadError {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(syntaxPalette.warning.color)
                        Text(error)
                            .font(.system(size: 13))
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(syntaxPalette.warningBackground.color)
                }

                if model.session.currentFile == nil {
                    EmptyStateView(model: model, palette: palette)
                } else {
                    ScrollView {
                        MarkdownDocumentView(parsed: model.session.parsed) { block in
                            BlockChrome(block: block)
                        }
                        .frame(maxWidth: readingWidth.points * fontScale, alignment: .leading)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 36)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .environment(\.reader, readerContext)
            .onChange(of: model.scrollTarget) { _, targetID in
                guard let targetID else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(targetID, anchor: .top)
                }
                model.scrollTarget = nil
            }
        }
    }

    nonisolated private static func highlightMatches(
        in input: AttributedString,
        query: String,
        color: Color
    ) -> AttributedString {
        guard !query.isEmpty else { return input }
        var copy = input
        let loweredQuery = query.lowercased()
        let plain = String(copy.characters).lowercased()
        var searchStart = plain.startIndex
        while let matchRange = plain.range(of: loweredQuery, range: searchStart..<plain.endIndex) {
            if let lower = AttributedString.Index(matchRange.lowerBound, within: copy),
               let upper = AttributedString.Index(matchRange.upperBound, within: copy) {
                copy[lower..<upper].backgroundColor = color
            }
            searchStart = matchRange.upperBound
        }
        return copy
    }
}
