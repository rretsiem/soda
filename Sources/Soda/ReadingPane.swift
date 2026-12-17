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
        let activeMatch = model.find.activeMatch
        let matchColor = syntaxPalette.findHighlight.color
        let activeColor = syntaxPalette.warning.color.opacity(0.85)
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
            highlight: { input, runID in
                ReadingPane.highlightMatches(
                    in: input,
                    runID: runID,
                    query: query,
                    activeMatch: activeMatch,
                    matchColor: matchColor,
                    activeColor: activeColor
                )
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
            .onChange(of: model.find.query) { _, _ in
                model.find.update(blocks: model.session.parsed.blocks)
            }
            .onChange(of: model.session.parsed) { _, parsed in
                if !model.find.query.isEmpty || !model.find.matches.isEmpty {
                    model.find.update(blocks: parsed.blocks)
                }
            }
            .onChange(of: model.find.activeMatch) { _, match in
                guard let match else { return }
                withAnimation(.easeInOut(duration: 0.2)) {
                    proxy.scrollTo(match.blockID, anchor: .center)
                }
            }
        }
    }

    nonisolated private static func highlightMatches(
        in input: AttributedString,
        runID: String,
        query: String,
        activeMatch: FindMatch?,
        matchColor: Color,
        activeColor: Color
    ) -> AttributedString {
        guard !query.isEmpty else { return input }
        var copy = input
        let plain = String(copy.characters)
        let ranges = FindMatcher.ranges(in: plain, query: query)
        guard !ranges.isEmpty else { return input }
        for (ordinal, matchRange) in ranges.enumerated() {
            if let lower = AttributedString.Index(matchRange.lowerBound, within: copy),
               let upper = AttributedString.Index(matchRange.upperBound, within: copy) {
                let isActive = activeMatch?.runID == runID && activeMatch?.ordinalInRun == ordinal
                copy[lower..<upper].backgroundColor = isActive ? activeColor : matchColor
            }
        }
        return copy
    }
}
