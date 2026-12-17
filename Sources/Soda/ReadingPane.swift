import SodaCore
import SodaUI
import SwiftUI

struct ReadingPane: View {
    let model: WindowModel
    let theme: SodaTheme
    let scheme: SchemeKind
    let palette: ThemePalette

    @AppStorage(AppSettings.fontStyle) private var fontStyleRaw: String = AppSettings.defaultFontStyle.rawValue
    @AppStorage(AppSettings.bodyFont) private var bodyFont: String = AppSettings.defaultBodyFont
    @AppStorage(AppSettings.monoFont) private var monoFont: String = AppSettings.defaultMonoFont
    @AppStorage(AppSettings.codeLigatures) private var codeLigatures: Bool = AppSettings.defaultCodeLigatures
    @AppStorage(AppSettings.fontScale) private var fontScale: Double = FontScale.defaultValue
    @AppStorage(AppSettings.readingWidth) private var readingWidthRaw: String = AppSettings.defaultReadingWidth.rawValue
    @AppStorage(AppSettings.checkboxWriteBack) private var checkboxWriteBack: Bool = AppSettings.defaultCheckboxWriteBack
    @AppStorage(AppSettings.autoFollow) private var defaultAutoFollow: Bool = AppSettings.defaultAutoFollow

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Non-observable box for scroll bookkeeping so updating these never invalidates `ReadingPane.body`.
    @MainActor
    private final class ScrollTracker {
        var anchoredBlockID: String?
        var lastObservedFile: URL?
        var isNearBottom = true
    }

    @State private var scrollPosition = ScrollPosition(idType: String.self)
    @State private var scrollTracker = ScrollTracker()
    @State private var pillChange: ChangeSet?
    @State private var pillDismissDeferred = false
    @State private var highlightChange: ChangeSet?
    @State private var summarizer = ChangeSummarizer()

    private struct FindSnapshot: Equatable {
        let query: String
        let parseRevision: UInt64
    }

    private var fontStyle: SodaFontStyle {
        SodaFontStyle(rawValue: fontStyleRaw) ?? AppSettings.defaultFontStyle
    }

    private var readingWidth: ReadingWidth {
        ReadingWidth(rawValue: readingWidthRaw) ?? AppSettings.defaultReadingWidth
    }

    private var syntaxPalette: SyntaxPalette {
        SyntaxPalette.palette(for: theme, scheme: scheme)
    }

    private var readerContext: ReaderContext {
        let query = model.find.query
        let activeMatch = model.find.activeMatch
        let matchColor = syntaxPalette.findHighlight.color
        let activeColor = syntaxPalette.activeFindHighlight.color
        let session = model.session
        let onToggle: (@MainActor @Sendable (Int) -> Void)? = checkboxWriteBack
            ? { @MainActor @Sendable line in session.toggleCheckbox(atLine: line) }
            : nil
        return ReaderContext(
            theme: theme,
            scheme: scheme,
            palette: palette,
            syntaxPalette: syntaxPalette,
            typography: Typography(
                fontStyle: fontStyle,
                bodyFontName: bodyFont,
                monoFontName: monoFont,
                codeLigatures: codeLigatures
            ),
            fontScale: fontScale,
            baseDirectory: session.baseDirectory,
            mermaidEnabled: true,
            findQuery: query,
            activeFindMatch: activeMatch,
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
                let changedIDs = Set(highlightChange?.changedIDs ?? [])
                let highlightToken = highlightChange?.token
                ScrollView {
                    MarkdownDocumentView(parsed: model.session.parsed) { block in
                        BlockChrome(
                            block: block,
                            highlightToken: changedIDs.contains(block.id) ? highlightToken : nil
                        )
                    }
                    .frame(maxWidth: readingWidth.points * fontScale, alignment: .leading)
                    .padding(.horizontal, 40)
                    .padding(.vertical, 36)
                    .frame(maxWidth: .infinity)
                }
                .contentMargins(.top, 16, for: .scrollContent)
                .scrollPosition($scrollPosition, anchor: .top)
                .onScrollGeometryChange(for: Bool.self) { geometry in
                    geometry.contentSize.height - geometry.contentOffset.y - geometry.containerSize.height <= 40
                } action: { _, nearBottom in
                    scrollTracker.isNearBottom = nearBottom
                }
                .onScrollPhaseChange { oldPhase, newPhase in
                    // Pause immediately when the user grabs the scroll view; only auto-resume once a user scroll settles near the bottom.
                    if newPhase == .interacting {
                        if !model.autoFollow.pausedByUser {
                            model.autoFollow.pausedByUser = true
                        }
                    } else if (oldPhase == .interacting || oldPhase == .decelerating) && newPhase == .idle {
                        model.autoFollow.pausedByUser = !scrollTracker.isNearBottom
                    }
                }
                .overlay(alignment: .top) {
                    if let change = pillChange {
                        ChangePill(
                            change: change,
                            palette: palette,
                            onJump: { id in
                                model.scrollTarget = id
                            },
                            onDismiss: {
                                dismissPill(token: change.token)
                            }
                        ) {
                            if summarizer.isAvailable && !change.changedIDs.isEmpty {
                                summarizeButton(for: change)
                            }
                        }
                        .padding(.top, 12)
                        .transition(reduceMotion ? .identity : .opacity.combined(with: .move(edge: .top)))
                        .task(id: change.token) {
                            await summarizer.probeAvailabilityIfNeeded()
                        }
                    }
                }
            }
        }
        .environment(\.reader, readerContext)
        .environment(\.openURL, OpenURLAction { url in
            model.openLink(url)
        })
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                let active = model.autoFollow.isEffective(defaultEnabled: defaultAutoFollow)
                Button {
                    model.autoFollow.toggle(defaultEnabled: defaultAutoFollow)
                } label: {
                    Label(
                        "Auto-Follow",
                        systemImage: active ? "arrow.down.to.line.circle.fill" : "arrow.down.to.line"
                    )
                }
                .help("Auto-Follow (⌥⌘F)")
                .accessibilityValue(active ? "On" : "Off")
            }
        }
        .onAppear {
            if model.session.parseRevision > 0 {
                scrollTracker.lastObservedFile = model.session.currentFile
            }
        }
        .onChange(of: scrollPosition.viewID(type: String.self)) { _, newID in
            if let newID {
                scrollTracker.anchoredBlockID = newID
            }
        }
        .onChange(of: model.session.currentFile) { _, _ in
            // Leave lastObservedFile unchanged until the new file's parsed content actually arrives.
            scrollTracker.anchoredBlockID = nil
            scrollTracker.isNearBottom = true
            pillChange = nil
            pillDismissDeferred = false
            highlightChange = nil
            summarizer.reset()
            model.autoFollow.pausedByUser = false
            scrollWithoutAnimation {
                scrollPosition = ScrollPosition(idType: String.self)
                scrollPosition.scrollTo(edge: .top)
            }
        }
        .onChange(of: model.session.lastChange) { _, change in
            summarizer.reset()
            pillDismissDeferred = false
            highlightChange = change
            withAnimation(Animation.easeOut(duration: 0.2).unlessReduced(reduceMotion)) {
                pillChange = change
            }
            guard let change, model.autoFollow.isEffective(defaultEnabled: defaultAutoFollow) else { return }
            if let lastID = change.changedIDs.last {
                scrollTo(lastID, anchor: .bottom)
            } else {
                scrollToBottom()
            }
        }
        .task(id: highlightChange?.token) {
            guard let token = highlightChange?.token else { return }
            do {
                try await Task.sleep(for: .milliseconds(3600))
            } catch {
                return
            }
            if highlightChange?.token == token {
                highlightChange = nil
            }
        }
        .onChange(of: model.scrollTarget) { _, targetID in
            guard let targetID else { return }
            scrollTo(targetID, anchor: .top)
            model.scrollTarget = nil
        }
        .onChange(of: model.find.query) { _, newQuery in
            if newQuery.isEmpty {
                model.find.clearMatches()
            }
        }
        .task(id: FindSnapshot(
            query: model.find.query,
            parseRevision: model.find.query.isEmpty ? 0 : model.session.parseRevision
        )) {
            let query = model.find.query
            guard !query.isEmpty else {
                model.find.clearMatches()
                return
            }
            let revision = model.session.parseRevision
            let blocks = model.session.parsed.blocks
            let worker = Task.detached(priority: .userInitiated) {
                FindMatcher.matches(in: blocks, query: query)
            }
            let matches = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled,
                  model.find.query == query,
                  model.session.parseRevision == revision else { return }
            model.find.applyMatches(matches)
        }
        .onChange(of: summarizer.showPopover) { _, isPresented in
            if !isPresented, pillDismissDeferred, let token = pillChange?.token {
                dismissPill(token: token)
            }
        }
        .onChange(of: model.session.parsed) { oldParsed, newParsed in
            if let anchor = model.pendingAnchor {
                model.pendingAnchor = nil
                if let headingID = LinkResolver.headingID(forAnchor: anchor, in: newParsed.outline) {
                    scrollTracker.lastObservedFile = model.session.currentFile
                    scrollTracker.anchoredBlockID = headingID
                    scrollTo(headingID, anchor: .top)
                    return
                }
            }

            let currentFile = model.session.currentFile
            guard currentFile != nil, currentFile == scrollTracker.lastObservedFile else {
                scrollTracker.lastObservedFile = currentFile
                scrollTracker.anchoredBlockID = nil
                scrollWithoutAnimation {
                    scrollPosition.scrollTo(edge: .top)
                }
                return
            }

            // If the anchored block was replaced in place (e.g. streaming rewrite),
            // stay on the block at the same index without animating.
            if !model.autoFollow.isEffective(defaultEnabled: defaultAutoFollow),
               let anchorID = scrollPosition.viewID(type: String.self) ?? scrollTracker.anchoredBlockID,
               let oldIndex = oldParsed.blocks.firstIndex(where: { $0.id == anchorID }),
               !newParsed.blocks.contains(where: { $0.id == anchorID }),
               !newParsed.blocks.isEmpty {
                let fallbackID = newParsed.blocks[min(oldIndex, newParsed.blocks.count - 1)].id
                scrollTracker.anchoredBlockID = fallbackID
                scrollWithoutAnimation {
                    scrollPosition.scrollTo(id: fallbackID, anchor: .top)
                }
            }
        }
        .onChange(of: model.find.activeMatch) { _, match in
            guard let match else { return }
            scrollTo(match.blockID, anchor: .center)
        }
    }

    private func scrollTo(_ id: String, anchor: UnitPoint) {
        performScroll {
            scrollPosition.scrollTo(id: id, anchor: anchor)
        }
    }

    private func scrollToBottom() {
        performScroll {
            scrollPosition.scrollTo(edge: .bottom)
        }
    }

    private func performScroll(_ action: () -> Void) {
        if reduceMotion {
            scrollWithoutAnimation(action)
        } else {
            withAnimation(Animation.easeInOut(duration: 0.2).unlessReduced(reduceMotion), action)
        }
    }

    private func scrollWithoutAnimation(_ action: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, action)
    }

    private func dismissPill(token: UUID) {
        guard pillChange?.token == token else { return }
        if summarizer.showPopover {
            pillDismissDeferred = true
            return
        }
        pillDismissDeferred = false
        withAnimation(Animation.easeOut(duration: 0.2).unlessReduced(reduceMotion)) {
            pillChange = nil
        }
    }

    @ViewBuilder
    private func summarizeButton(for change: ChangeSet) -> some View {
        Button {
            if summarizer.showPopover {
                summarizer.showPopover = false
            } else {
                summarizer.showPopover = true
                if summarizer.summary == nil && !summarizer.isSummarizing {
                    summarizer.summarize(
                        change: change,
                        parsed: model.session.parsed,
                        rawSource: model.session.rawSource
                    )
                }
            }
        } label: {
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(palette.accent.color)
        }
        .buttonStyle(.plain)
        .help("Summarize changes")
        .accessibilityLabel("Summarize changes")
        .popover(isPresented: $summarizer.showPopover, arrowEdge: .bottom) {
            summaryPopover
        }
    }

    private var summaryPopover: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .foregroundStyle(palette.accent.color)
                    .accessibilityHidden(true)
                Text("Summary")
                    .font(.system(size: 12, weight: .semibold))
            }
            if summarizer.isSummarizing {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("Summarizing changes…")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
            } else if let error = summarizer.errorMessage {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let summary = summarizer.summary {
                Text(summary)
                    .font(.system(size: 12))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(width: 280, alignment: .leading)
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
