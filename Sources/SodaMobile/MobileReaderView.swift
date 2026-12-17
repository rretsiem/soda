import SodaCore
import SodaUI
import SwiftUI
import UIKit

struct MobileReaderView: View {
    let session: MobileDocumentSession

    @Environment(\.colorScheme) private var systemScheme
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.horizontalSizeClass) private var sizeClass

    @AppStorage(AppSettings.appearance) private var appearanceRaw: String = AppSettings.defaultAppearance.rawValue
    @AppStorage(AppSettings.theme) private var themeRaw: String = AppSettings.defaultTheme.rawValue
    @AppStorage(AppSettings.fontStyle) private var fontStyleRaw: String = AppSettings.defaultFontStyle.rawValue
    @AppStorage(AppSettings.bodyFont) private var bodyFont: String = AppSettings.defaultBodyFont
    @AppStorage(AppSettings.monoFont) private var monoFont: String = AppSettings.defaultMonoFont
    @AppStorage(AppSettings.codeLigatures) private var codeLigatures: Bool = AppSettings.defaultCodeLigatures
    @AppStorage(AppSettings.fontScale) private var fontScale: Double = FontScale.defaultValue
    @AppStorage(AppSettings.readingWidth) private var readingWidthRaw: String = AppSettings.defaultReadingWidth.rawValue
    @AppStorage(AppSettings.checkboxWriteBack) private var checkboxWriteBack: Bool = AppSettings.defaultCheckboxWriteBack

    @State private var scrollPosition = ScrollPosition(idType: String.self)
    @State private var showOutline = false
    @State private var showAppearance = false
    @State private var showFind = false
    @State private var findQuery = ""
    @State private var matches: [FindMatch] = []
    @State private var activeMatchIndex = 0
    @State private var focusMode = false
    @State private var commentTarget: CommentSheetTarget?
    @State private var copiedFeedback = false

    private struct CommentSheetTarget: Identifiable {
        let id: String
        let blockID: String
        let existing: ReviewComment?
    }

    private struct FindKey: Equatable {
        let query: String
        let revision: UInt64
    }

    private var theme: SodaTheme { SodaTheme(rawValue: themeRaw) ?? AppSettings.defaultTheme }
    private var appearance: SodaAppearance { SodaAppearance(rawValue: appearanceRaw) ?? AppSettings.defaultAppearance }
    private var scheme: SchemeKind { appearance.schemeKind ?? SchemeKind(systemScheme) }
    private var fontStyle: SodaFontStyle { SodaFontStyle(rawValue: fontStyleRaw) ?? AppSettings.defaultFontStyle }
    private var readingWidth: ReadingWidth { ReadingWidth(rawValue: readingWidthRaw) ?? AppSettings.defaultReadingWidth }
    private var syntaxPalette: SyntaxPalette { SyntaxPalette.palette(for: theme, scheme: scheme) }
    private var palette: ThemePalette {
        let base = theme.palette(for: scheme)
        return contrast == .increased ? base.increasedContrast : base
    }
    private var activeMatch: FindMatch? {
        guard activeMatchIndex >= 0, activeMatchIndex < matches.count else { return nil }
        return matches[activeMatchIndex]
    }

    private var readerContext: ReaderContext {
        let query = showFind ? findQuery : ""
        let currentMatch = showFind ? activeMatch : nil
        let matchColor = syntaxPalette.findHighlight.color
        let activeColor = syntaxPalette.activeFindHighlight.color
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
            activeFindMatch: currentMatch,
            onToggleCheckbox: onToggle,
            highlight: { input, runID in
                Self.highlightMatches(
                    in: input,
                    runID: runID,
                    query: query,
                    activeMatch: currentMatch,
                    matchColor: matchColor,
                    activeColor: activeColor
                )
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            if showFind {
                findBar
            }

            if let error = session.loadError {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(syntaxPalette.warning.color)
                    Text(error)
                        .font(.footnote)
                    Spacer()
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(syntaxPalette.warningBackground.color)
            }

            ScrollView {
                let horizontalPadding: CGFloat = sizeClass == .regular ? 40 : 18
                MarkdownDocumentView(parsed: session.parsed) { block in
                    MobileBlockChrome(
                        block: block,
                        comments: session.commentsByBlock[block.id] ?? [],
                        palette: palette,
                        canComment: session.parsed.sourceLines[block.id] != nil,
                        onAdd: {
                            commentTarget = CommentSheetTarget(id: "new-\(block.id)", blockID: block.id, existing: nil)
                        },
                        onEdit: { comment in
                            commentTarget = CommentSheetTarget(id: comment.id, blockID: block.id, existing: comment)
                        },
                        onResolve: { comment in
                            session.resolveComment(comment)
                        }
                    )
                }
                .frame(maxWidth: readingWidth.points * fontScale, alignment: .leading)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 24)
                .frame(maxWidth: .infinity)
            }
            .scrollPosition($scrollPosition, anchor: .top)

            if !focusMode {
                statusFooter
            }
        }
        .background(palette.background.color.ignoresSafeArea())
        .environment(\.reader, readerContext)
        .navigationTitle(session.title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(focusMode ? .hidden : .automatic, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                if !session.comments.isEmpty {
                    Button {
                        let feedback = session.formattedFeedback()
                        if !feedback.isEmpty {
                            UIPasteboard.general.string = feedback
                            copiedFeedback = true
                            Task { @MainActor in
                                try? await Task.sleep(for: .seconds(1.4))
                                copiedFeedback = false
                            }
                        }
                    } label: {
                        Image(systemName: copiedFeedback ? "checkmark" : "bubble.left.and.text.bubble.right")
                    }
                    .accessibilityLabel("Copy review feedback")
                }

                Button {
                    showFind.toggle()
                    if !showFind { findQuery = "" }
                } label: {
                    Image(systemName: "magnifyingglass")
                }
                .keyboardShortcut("f", modifiers: .command)
                .accessibilityLabel("Find in document")

                Button {
                    showAppearance = true
                } label: {
                    Image(systemName: "textformat.size")
                }
                .accessibilityLabel("Appearance")

                Button {
                    showOutline = true
                } label: {
                    Image(systemName: "list.bullet.indent")
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
                .accessibilityLabel("Outline")

                Button {
                    focusMode.toggle()
                } label: {
                    Image(systemName: focusMode ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                }
                .keyboardShortcut("f", modifiers: [.command, .shift])
                .accessibilityLabel("Focus mode")
            }
        }
        .overlay(alignment: .topTrailing) {
            if focusMode {
                Button("Done") {
                    focusMode = false
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .padding()
                .keyboardShortcut(.escape, modifiers: [])
            }
        }
        .sheet(isPresented: $showOutline) {
            outlineSheet
        }
        .sheet(isPresented: $showAppearance) {
            appearanceSheet
        }
        .sheet(item: $commentTarget) { target in
            MobileCommentSheet(
                initialText: target.existing?.text ?? "",
                isEditing: target.existing != nil,
                onSave: { draft in
                    if let existing = target.existing {
                        session.updateComment(existing, text: draft)
                    } else {
                        session.addComment(draft, for: target.blockID)
                    }
                    commentTarget = nil
                },
                onResolve: target.existing.map { existing in
                    {
                        session.resolveComment(existing)
                        commentTarget = nil
                    }
                },
                onCancel: {
                    commentTarget = nil
                }
            )
            .presentationDetents([.medium])
        }
        .task(id: FindKey(query: showFind ? findQuery : "", revision: showFind && !findQuery.isEmpty ? session.parseRevision : 0)) {
            guard showFind, !findQuery.isEmpty else {
                matches = []
                activeMatchIndex = 0
                return
            }
            let query = findQuery
            let blocks = session.parsed.blocks
            let worker = Task.detached(priority: .userInitiated) {
                FindMatcher.matches(in: blocks, query: query)
            }
            let found = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled else { return }
            matches = found
            activeMatchIndex = 0
            if let first = found.first {
                scrollPosition.scrollTo(id: first.blockID, anchor: .center)
            }
        }
        .onChange(of: session.currentFile) { _, _ in
            scrollPosition.scrollTo(edge: .top)
        }
    }

    private var findBar: some View {
        HStack(spacing: 8) {
            TextField("Find in document", text: $findQuery)
                .textFieldStyle(.roundedBorder)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .onSubmit { stepMatch(by: 1) }

            if !findQuery.isEmpty {
                Text(matches.isEmpty ? "0" : "\(activeMatchIndex + 1)/\(matches.count)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Button { stepMatch(by: -1) } label: { Image(systemName: "chevron.up") }
                .disabled(matches.isEmpty)
            Button { stepMatch(by: 1) } label: { Image(systemName: "chevron.down") }
                .disabled(matches.isEmpty)
            Button("Done") {
                showFind = false
                findQuery = ""
            }
            .font(.subheadline)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(.bar)
    }

    private func stepMatch(by delta: Int) {
        guard !matches.isEmpty else { return }
        activeMatchIndex = (activeMatchIndex + delta + matches.count) % matches.count
        scrollPosition.scrollTo(id: matches[activeMatchIndex].blockID, anchor: .center)
    }

    private var statusFooter: some View {
        HStack {
            Text(session.wordCount == 1 ? "1 word" : "\(session.wordCount.formatted()) words")
                .monospacedDigit()
            Spacer()
            if !session.hasFolderAccess {
                Text("Single file")
                    .foregroundStyle(.tertiary)
            }
            if let modified = session.modifiedDate {
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    Text("Modified \(modified.formatted(.relative(presentation: .named)))")
                        .monospacedDigit()
                }
            }
        }
        .font(.caption2)
        .foregroundStyle(palette.secondaryText.color)
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .background(palette.background.color)
        .overlay(alignment: .top) {
            Rectangle().fill(palette.border.color).frame(height: 0.5)
        }
    }

    private var outlineSheet: some View {
        NavigationStack {
            List(session.parsed.outline) { heading in
                Button {
                    showOutline = false
                    scrollPosition.scrollTo(id: heading.id, anchor: .top)
                } label: {
                    Text(heading.title)
                        .padding(.leading, CGFloat(max(0, heading.level - 1)) * 14)
                        .foregroundStyle(.primary)
                }
            }
            .overlay {
                if session.parsed.outline.isEmpty {
                    ContentUnavailableView("No Headings", systemImage: "list.bullet.indent")
                }
            }
            .navigationTitle("Outline")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showOutline = false }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var appearanceSheet: some View {
        NavigationStack {
            Form {
                Picker("Appearance", selection: $appearanceRaw) {
                    ForEach(SodaAppearance.allCases) { mode in
                        Text(mode.label).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Picker("Theme", selection: $themeRaw) {
                    ForEach(SodaTheme.allCases) { item in
                        Text(item.label).tag(item.rawValue)
                    }
                }

                Picker("Font", selection: $fontStyleRaw) {
                    ForEach(SodaFontStyle.allCases) { style in
                        Text(style.label).tag(style.rawValue)
                    }
                }

                HStack {
                    Text("Text Size")
                    Spacer()
                    Text("\(Int((fontScale * 100).rounded()))%")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                    Stepper("", value: $fontScale, in: FontScale.range, step: FontScale.step)
                        .labelsHidden()
                }

                Toggle("Allow checkbox edits", isOn: $checkboxWriteBack)
                Toggle("Code ligatures", isOn: $codeLigatures)
            }
            .navigationTitle("Appearance")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showAppearance = false }
                }
            }
        }
        .presentationDetents([.medium])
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

private struct MobileBlockChrome: ViewModifier {
    let block: MarkdownBlock
    let comments: [ReviewComment]
    let palette: ThemePalette
    let canComment: Bool
    let onAdd: () -> Void
    let onEdit: (ReviewComment) -> Void
    let onResolve: (ReviewComment) -> Void

    func body(content: Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .contextMenu {
                    if canComment {
                        if let first = comments.first {
                            Button("Edit Comment") { onEdit(first) }
                            Button("Resolve Comment", role: .destructive) { onResolve(first) }
                        } else {
                            Button("Add Comment", action: onAdd)
                        }
                    }
                }

            ForEach(comments) { comment in
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Image(systemName: "bubble.left.fill")
                        .font(.caption2)
                        .foregroundStyle(palette.accent.color)
                    Text(comment.text)
                        .font(.footnote)
                        .foregroundStyle(palette.text.color)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 6)
                    Button("Edit") { onEdit(comment) }
                        .font(.caption.weight(.medium))
                    Button("Resolve", role: .destructive) { onResolve(comment) }
                        .font(.caption.weight(.medium))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(palette.accent.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
        }
    }
}

private struct MobileCommentSheet: View {
    let initialText: String
    let isEditing: Bool
    let onSave: (String) -> Void
    let onResolve: (() -> Void)?
    let onCancel: () -> Void

    @State private var draft: String
    @FocusState private var isFocused: Bool

    init(
        initialText: String,
        isEditing: Bool,
        onSave: @escaping (String) -> Void,
        onResolve: (() -> Void)?,
        onCancel: @escaping () -> Void
    ) {
        self.initialText = initialText
        self.isEditing = isEditing
        self.onSave = onSave
        self.onResolve = onResolve
        self.onCancel = onCancel
        _draft = State(initialValue: initialText)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                TextEditor(text: $draft)
                    .focused($isFocused)
                    .padding(8)
                    .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
                if let onResolve {
                    Button("Resolve Comment", role: .destructive, action: onResolve)
                        .buttonStyle(.bordered)
                }
            }
            .padding()
            .navigationTitle(isEditing ? "Edit Comment" : "Add Comment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { onSave(draft) }
                        .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .onAppear { isFocused = true }
        }
    }
}
