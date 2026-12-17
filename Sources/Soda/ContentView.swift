import SodaCore
import SodaUI
import SwiftUI

struct ContentView: View {
    @State private var model = WindowModel()

    @AppStorage(AppSettings.appearance) private var appearanceRaw: String = AppSettings.defaultAppearance.rawValue
    @AppStorage(AppSettings.theme) private var themeRaw: String = AppSettings.defaultTheme.rawValue
    @AppStorage(AppSettings.restoreLastFile) private var restoreLastFile: Bool = AppSettings.defaultRestoreLastFile

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openWindow) private var openWindow

    @Binding var target: URL?

    private var appearance: SodaAppearance {
        SodaAppearance(rawValue: appearanceRaw) ?? AppSettings.defaultAppearance
    }

    private var theme: SodaTheme {
        SodaTheme(rawValue: themeRaw) ?? AppSettings.defaultTheme
    }

    private var scheme: SchemeKind {
        appearance.schemeKind ?? SchemeKind(systemColorScheme)
    }

    private var palette: ThemePalette {
        let base = theme.palette(for: scheme)
        return colorSchemeContrast == .increased ? base.increasedContrast : base
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $model.columnVisibility) {
            SidebarView(session: model.session)
                .navigationSplitViewColumnWidth(min: 180, ideal: 230, max: 340)
        } detail: {
            VStack(spacing: 0) {
                ReadingPane(model: model, theme: theme, scheme: scheme, palette: palette)
                if !model.focus.isOn {
                    StatusBar(model: model, palette: palette)
                }
            }
            .background(palette.background.color)
            .environment(model)
            .overlay {
                if model.isDropTargeted {
                    RoundedRectangle(cornerRadius: 12)
                        .strokeBorder(palette.accent.color, style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
                        .padding(12)
                }
            }
        }
        .inspector(isPresented: $model.showOutline) {
            OutlineInspector(model: model)
                .inspectorColumnWidth(min: 180, ideal: 220, max: 300)
        }
        .navigationTitle(model.session.windowTitle)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                if !model.review.comments.isEmpty {
                    let count = model.review.comments.count
                    Button {
                        model.review.copyFeedback(from: model.session)
                    } label: {
                        if model.review.didCopyFeedback {
                            Label("Copied", systemImage: "checkmark")
                        } else {
                            HStack(spacing: 4) {
                                Image(systemName: "bubble.left.and.text.bubble.right")
                                Text("Copy Feedback")
                                Text("\(count)")
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .help("Copy all review comments for an agent (⌘⇧C)")
                    .accessibilityLabel("Copy feedback, \(count) \(count == 1 ? "comment" : "comments")")
                }

                Button {
                    model.showAppearancePopover.toggle()
                } label: {
                    Label("Appearance", systemImage: "textformat.size")
                }
                .help("Appearance & Themes")
                .popover(isPresented: $model.showAppearancePopover, arrowEdge: .bottom) {
                    AppearancePopoverView()
                }

                Button {
                    model.toggleOutline()
                } label: {
                    Label("Outline", systemImage: "list.bullet.indent")
                }
                .help("Toggle Document Outline (⌘⇧O)")
            }
        }
        .toolbarVisibility(model.focus.isOn ? .hidden : .automatic, for: .windowToolbar)
        .onAppear {
            var isInitial = false
            var shouldRestore = false
            if target == nil {
                isInitial = !AppRouter.shared.hasHandledInitialWindow
                if let initial = AppRouter.shared.consumePendingForInitialWindow() {
                    target = initial
                } else if isInitial, restoreLastFile {
                    shouldRestore = true
                }
            }
            let claim: ((URL) -> Bool)? = (isInitial && target == nil) ? { [weak model] url in
                guard let model, model.session.currentFile == nil, model.session.rootFolder == nil else { return false }
                target = url
                return true
            } : nil
            AppRouter.shared.register(openWindow: openWindow, claimBlankWindow: claim)
            if shouldRestore {
                // Yield once so cold-launch application(_:open:) URLs claim this window before restoring the previous file.
                Task { @MainActor in
                    await Task.yield()
                    guard target == nil,
                          model.session.currentFile == nil,
                          model.session.rootFolder == nil,
                          let last = model.session.recentFiles.first else { return }
                    target = OpenTarget.canonical(last)
                }
            }
        }
        .onChange(of: reduceMotion, initial: true) { _, newValue in
            model.reduceMotion = newValue
        }
        .onChange(of: target, initial: true) { _, newValue in
            guard let newValue else { return }
            let canonical = (newValue == model.session.currentFile || newValue == model.session.rootFolder)
                ? newValue
                : OpenTarget.canonical(newValue)
            if canonical != model.session.currentFile && canonical != model.session.rootFolder {
                model.open(canonical)
            }
        }
        .onChange(of: model.columnVisibility, initial: true) { _, visibility in
            if visibility != .detailOnly {
                model.session.ensureFolderScanned()
            }
        }
        .onChange(of: model.session.currentFile) { _, _ in
            syncTargetFromSession()
        }
        .onChange(of: model.session.rootFolder) { _, _ in
            syncTargetFromSession()
        }
        .task(id: model.session.parseRevision) {
            let source = model.session.rawSource
            let sourceLines = model.session.parsed.sourceLines
            guard source.contains("<!--") else {
                model.review.applyExtracted([])
                return
            }
            let worker = Task.detached(priority: .userInitiated) {
                ReviewComments.extract(from: source, sourceLines: sourceLines)
            }
            let extracted = await withTaskCancellationHandler {
                await worker.value
            } onCancel: {
                worker.cancel()
            }
            guard !Task.isCancelled else { return }
            model.review.applyExtracted(extracted)
        }
        .confirmationDialog(
            "Clear all review comments?",
            isPresented: Binding(
                get: { model.review.showClearConfirmation },
                set: { model.review.showClearConfirmation = $0 }
            ),
            titleVisibility: .visible
        ) {
            Button("Clear All Comments", role: .destructive) {
                model.review.clearAll(in: model.session)
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            let count = model.review.comments.count
            Text("This removes \(count) inline \(count == 1 ? "comment" : "comments") from \(model.session.windowTitle).")
        }
        .onDrop(of: [.fileURL], isTargeted: $model.isDropTargeted) { providers in
            model.handleDrop(providers: providers)
        }
        .onExitCommand {
            if model.focus.isOn && !model.find.isPresented {
                model.exitFocusMode()
            }
        }
        .focusedSceneValue(\.windowModel, model)
    }

    private func syncTargetFromSession() {
        let desired = model.session.currentFile ?? model.session.rootFolder
        if desired != target {
            target = desired
        }
    }
}
