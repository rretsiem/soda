import AppKit
import SodaCore
import SwiftUI
import UniformTypeIdentifiers

struct ContentView: View {
    @State private var session = DocumentSession()
    @State private var columnVisibility: NavigationSplitViewVisibility = .detailOnly
    @State private var showOutline = false
    @State private var showFindBar = false
    @State private var showAppearancePopover = false
    @State private var searchQuery = ""
    @State private var isDropTargeted = false

    @AppStorage("soda.appearance") private var appearanceRaw: String = SodaAppearance.system.rawValue
    @AppStorage("soda.theme") private var themeRaw: String = SodaTheme.default.rawValue
    @AppStorage("soda.fontStyle") private var fontStyleRaw: String = SodaFontStyle.sans.rawValue
    @AppStorage("soda.fontScale") private var fontScale: Double = 1.0

    @Environment(\.colorScheme) private var systemColorScheme
    @FocusState private var findFieldFocused: Bool

    let initialURL: URL?

    private var appearance: SodaAppearance {
        SodaAppearance(rawValue: appearanceRaw) ?? .system
    }

    private var theme: SodaTheme {
        SodaTheme(rawValue: themeRaw) ?? .default
    }

    private var fontDesign: Font.Design {
        (SodaFontStyle(rawValue: fontStyleRaw) ?? .sans).design
    }

    private var palette: ThemePalette {
        theme.palette(for: appearance.colorScheme ?? systemColorScheme)
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarView
                .navigationSplitViewColumnWidth(min: 180, ideal: 230, max: 340)
        } detail: {
            detailView
                .background(palette.background)
        }
        .inspector(isPresented: $showOutline) {
            outlineInspector
                .inspectorColumnWidth(min: 180, ideal: 220, max: 300)
        }
        .navigationTitle(session.windowTitle)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    showAppearancePopover.toggle()
                } label: {
                    Label("Appearance", systemImage: "textformat.size")
                }
                .help("Appearance & Themes")
                .popover(isPresented: $showAppearancePopover, arrowEdge: .bottom) {
                    AppearancePopoverView()
                }

                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        showOutline.toggle()
                    }
                } label: {
                    Label("Outline", systemImage: "list.bullet.indent")
                }
                .help("Toggle Document Outline (⌘⇧O)")
            }
        }
        .preferredColorScheme(appearance.colorScheme)
        .onAppear {
            if let initialURL {
                let openedFolder = session.open(initialURL)
                if openedFolder {
                    columnVisibility = .all
                }
            }
        }
        .onDisappear {
            session.stopWatching()
        }
        .onOpenURL { url in
            let openedFolder = session.open(url)
            if openedFolder {
                columnVisibility = .all
            }
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleDrop(providers: providers)
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaOpenFile)) { _ in
            presentOpenPanel()
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaOpenExternalURL)) { note in
            if let url = note.object as? URL {
                let openedFolder = session.open(url)
                if openedFolder {
                    columnVisibility = .all
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaToggleSidebar)) { _ in
            withAnimation(.easeInOut(duration: 0.18)) {
                columnVisibility = (columnVisibility == .detailOnly) ? .all : .detailOnly
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaToggleOutline)) { _ in
            withAnimation(.easeInOut(duration: 0.18)) {
                showOutline.toggle()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaToggleFind)) { _ in
            withAnimation(.easeInOut(duration: 0.15)) {
                showFindBar.toggle()
                if showFindBar {
                    findFieldFocused = true
                } else {
                    searchQuery = ""
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaZoom)) { note in
            guard let delta = note.object as? Double else { return }
            if delta == 0 {
                fontScale = 1.0
            } else {
                fontScale = min(1.8, max(0.7, (fontScale + delta * 0.1).rounded(toPlaces: 2)))
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaSelectTheme)) { note in
            if let selected = note.object as? SodaTheme {
                themeRaw = selected.rawValue
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .sodaSelectAppearance)) { note in
            if let selected = note.object as? SodaAppearance {
                appearanceRaw = selected.rawValue
            }
        }
    }

    @ViewBuilder
    private var sidebarView: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let root = session.rootFolder {
                HStack {
                    Text(root.lastPathComponent)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Button {
                        session.refreshFolder()
                    } label: {
                        Image(systemName: "arrow.clockwise")
                            .font(.system(size: 11))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
                    .help("Refresh folder")
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }

            if session.folderEntries.isEmpty {
                ContentUnavailableView(
                    "No Markdown Files",
                    systemImage: "doc.text",
                    description: Text("Open a folder or drop a .md file.")
                )
            } else {
                List(session.folderEntries, children: \.children, selection: Binding(
                    get: { session.currentFile },
                    set: { newValue in
                        if let url = newValue, FolderScanner.isMarkdownFile(url) {
                            session.selectSidebarFile(url)
                        }
                    }
                )) { entry in
                    Label(entry.name, systemImage: entry.isDirectory ? "folder" : "doc.text")
                        .font(.system(size: 13))
                        .lineLimit(1)
                        .tag(entry.url)
                }
                .listStyle(.sidebar)
            }
        }
    }

    @ViewBuilder
    private var detailView: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                if showFindBar {
                    findBar
                }

                if let error = session.loadError {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text(error)
                            .font(.system(size: 13))
                        Spacer()
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.orange.opacity(0.12))
                }

                if session.currentFile == nil {
                    emptyStateView
                } else {
                    ScrollView {
                        MarkdownDocumentView(
                            blocks: session.parsed.blocks,
                            baseDirectory: session.baseDirectory,
                            palette: palette,
                            fontDesign: fontDesign,
                            fontScale: fontScale,
                            searchQuery: searchQuery,
                            onToggleCheckbox: { line in
                                session.toggleCheckbox(atLine: line)
                            }
                        )
                        .frame(maxWidth: 740, alignment: .leading)
                        .padding(.horizontal, 40)
                        .padding(.vertical, 36)
                        .frame(maxWidth: .infinity)
                    }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: .sodaJumpToHeading)) { note in
                if let headingID = note.object as? String {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        proxy.scrollTo(headingID, anchor: .top)
                    }
                }
            }
        }
        .overlay {
            if isDropTargeted {
                RoundedRectangle(cornerRadius: 12)
                    .strokeBorder(palette.accent, style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
                    .padding(12)
            }
        }
    }

    private var findBar: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(palette.secondaryText)
            TextField("Find in document…", text: $searchQuery)
                .textFieldStyle(.plain)
                .focused($findFieldFocused)
                .onExitCommand {
                    showFindBar = false
                    searchQuery = ""
                }
            if !searchQuery.isEmpty {
                Button {
                    searchQuery = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(palette.secondaryText)
                }
                .buttonStyle(.plain)
            }
            Button("Done") {
                showFindBar = false
                searchQuery = ""
            }
            .buttonStyle(.plain)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(palette.secondaryText)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(palette.codeBackground)
        .overlay(alignment: .bottom) {
            Rectangle().fill(palette.border).frame(height: 1)
        }
    }

    private var outlineInspector: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Outline")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)

            if session.parsed.outline.isEmpty {
                ContentUnavailableView(
                    "No Headings",
                    systemImage: "list.bullet.indent",
                    description: Text("Headings in this document appear here.")
                )
            } else {
                List(session.parsed.outline) { heading in
                    Button {
                        NotificationCenter.default.post(name: .sodaJumpToHeading, object: heading.id)
                    } label: {
                        Text(heading.title)
                            .font(.system(size: heading.level <= 2 ? 13 : 12, weight: heading.level == 1 ? .semibold : .regular))
                            .foregroundStyle(heading.level == 1 ? .primary : .secondary)
                            .lineLimit(1)
                            .padding(.leading, CGFloat(max(0, heading.level - 1)) * 12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
                .listStyle(.sidebar)
            }
        }
    }

    private var emptyStateView: some View {
        VStack(spacing: 20) {
            Image(systemName: "doc.richtext")
                .font(.system(size: 42, weight: .ultraLight))
                .foregroundStyle(palette.secondaryText)

            VStack(spacing: 6) {
                Text("Soda")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(palette.text)
                Text("Drop a Markdown file or folder here, or open one.")
                    .font(.system(size: 14))
                    .foregroundStyle(palette.secondaryText)
            }

            Button("Open File or Folder…") {
                presentOpenPanel()
            }
            .keyboardShortcut("o", modifiers: .command)
            .buttonStyle(.borderedProminent)

            if !session.recentFiles.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Recent")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(palette.secondaryText)
                        .padding(.bottom, 2)

                    ForEach(session.recentFiles, id: \.self) { url in
                        Button {
                            session.open(url)
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "doc.text")
                                    .foregroundStyle(palette.secondaryText)
                                Text(url.lastPathComponent)
                                    .foregroundStyle(palette.text)
                                Spacer()
                                Text(url.deletingLastPathComponent().lastPathComponent)
                                    .font(.system(size: 12))
                                    .foregroundStyle(palette.secondaryText)
                            }
                            .font(.system(size: 13))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: 360)
                .padding(.top, 8)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func presentOpenPanel() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [
            UTType(filenameExtension: "md") ?? .plainText,
            UTType(filenameExtension: "markdown") ?? .plainText,
            .folder
        ]
        if panel.runModal() == .OK, let url = panel.url {
            let openedFolder = session.open(url)
            if openedFolder {
                columnVisibility = .all
            }
        }
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            Task { @MainActor in
                let openedFolder = session.open(url)
                if openedFolder {
                    columnVisibility = .all
                }
            }
        }
        return true
    }
}

private extension Double {
    func rounded(toPlaces places: Int) -> Double {
        let factor = pow(10.0, Double(places))
        return (self * factor).rounded() / factor
    }
}
