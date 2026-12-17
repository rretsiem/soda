import SodaCore
import SodaUI
import SwiftUI

struct ContentView: View {
    @State private var model = WindowModel()

    @AppStorage(AppSettings.appearance) private var appearanceRaw: String = AppSettings.defaultAppearance.rawValue
    @AppStorage(AppSettings.theme) private var themeRaw: String = AppSettings.defaultTheme.rawValue
    @AppStorage(AppSettings.restoreLastFile) private var restoreLastFile: Bool = AppSettings.defaultRestoreLastFile

    @Environment(\.colorScheme) private var systemColorScheme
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
        theme.palette(for: scheme)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $model.columnVisibility) {
            SidebarView(session: model.session)
                .navigationSplitViewColumnWidth(min: 180, ideal: 230, max: 340)
        } detail: {
            VStack(spacing: 0) {
                ReadingPane(model: model, theme: theme, scheme: scheme)
                if !model.focus.isOn {
                    StatusBar(model: model, palette: palette)
                }
            }
            .background(palette.background.color)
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
        .preferredColorScheme(appearance.colorScheme)
        .onAppear {
            if target == nil {
                let isInitial = !AppRouter.shared.hasHandledInitialWindow
                if let initial = AppRouter.shared.consumePendingForInitialWindow() {
                    target = initial
                } else if isInitial, restoreLastFile, let last = model.session.recentFiles.first {
                    target = OpenTarget.canonical(last)
                }
            }
            AppRouter.shared.register(openWindow: openWindow)
        }
        .onChange(of: target, initial: true) { _, newValue in
            guard let newValue else { return }
            let canonical = OpenTarget.canonical(newValue)
            let current = model.session.currentFile.map(OpenTarget.canonical)
            let root = model.session.rootFolder.map(OpenTarget.canonical)
            if canonical != current && canonical != root {
                model.open(canonical)
            }
        }
        .onChange(of: model.session.currentFile) { _, _ in
            syncTargetFromSession()
        }
        .onChange(of: model.session.rootFolder) { _, _ in
            syncTargetFromSession()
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
        let desired = (model.session.currentFile ?? model.session.rootFolder).map(OpenTarget.canonical)
        let current = target.map(OpenTarget.canonical)
        if desired != current {
            target = desired
        }
    }
}
