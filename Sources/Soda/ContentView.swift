import SodaCore
import SodaUI
import SwiftUI

struct ContentView: View {
    @State private var model = WindowModel()

    @AppStorage(AppSettings.appearance) private var appearanceRaw: String = AppSettings.defaultAppearance.rawValue
    @AppStorage(AppSettings.theme) private var themeRaw: String = AppSettings.defaultTheme.rawValue

    @Environment(\.colorScheme) private var systemColorScheme

    let initialURL: URL?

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
                StatusBar()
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
        .preferredColorScheme(appearance.colorScheme)
        .onAppear {
            if let initialURL {
                model.open(initialURL)
            }
        }
        .onDisappear {
            model.session.stopWatching()
        }
        .onOpenURL { url in
            model.open(url)
        }
        .onDrop(of: [.fileURL], isTargeted: $model.isDropTargeted) { providers in
            model.handleDrop(providers: providers)
        }
        .focusedSceneValue(\.windowModel, model)
    }
}
