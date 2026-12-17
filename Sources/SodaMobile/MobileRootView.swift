import SodaCore
import SwiftUI
import UniformTypeIdentifiers

private extension UTType {
    static let markdown = UTType(importedAs: "net.daringfireball.markdown")
}

struct MobileRootView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var session = MobileDocumentSession()
    @State private var columnVisibility: NavigationSplitViewVisibility = .automatic
    @State private var showFileImporter = false
    @State private var showFolderImporter = false
    @State private var showDocument = false

    private let router = MobileAppRouter.shared

    var body: some View {
        Group {
            if sizeClass == .regular {
                NavigationSplitView(columnVisibility: $columnVisibility) {
                    libraryList
                } detail: {
                    detailContent
                }
            } else {
                NavigationStack {
                    libraryList
                        .navigationDestination(isPresented: $showDocument) {
                            detailContent
                        }
                }
            }
        }
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.markdown, .plainText],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                openAndPresent(url)
            }
        }
        .fileImporter(
            isPresented: $showFolderImporter,
            allowedContentTypes: [.folder],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                session.open(url)
                if sizeClass == .regular {
                    columnVisibility = .all
                }
            }
        }
        .onAppear {
            if let pending = router.consumePending() {
                openAndPresent(pending)
            }
        }
        .onChange(of: router.pendingURL) { _, newURL in
            guard newURL != nil, let pending = router.consumePending() else { return }
            openAndPresent(pending)
        }
    }

    private var libraryList: some View {
        List {
            Section {
                Button {
                    showFileImporter = true
                } label: {
                    Label("Open Markdown File…", systemImage: "doc.text")
                }
                Button {
                    showFolderImporter = true
                } label: {
                    Label("Open Folder…", systemImage: "folder")
                }
            }

            if let root = session.rootFolder, !session.folderEntries.isEmpty {
                Section(root.lastPathComponent) {
                    OutlineGroup(session.folderEntries, children: \.children) { entry in
                        if entry.isDirectory {
                            Label(entry.name, systemImage: "folder")
                        } else {
                            Button {
                                openAndPresent(entry.url)
                            } label: {
                                Label(entry.name, systemImage: "doc.text")
                            }
                            .foregroundStyle(.primary)
                        }
                    }
                }
            }

            if !session.pinnedFolders.isEmpty {
                Section("Pinned Folders") {
                    ForEach(session.pinnedFolders) { folder in
                        Button {
                            session.openBookmark(folder)
                        } label: {
                            Label(folder.name, systemImage: "folder")
                        }
                        .foregroundStyle(.primary)
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            session.removePinnedFolder(session.pinnedFolders[index])
                        }
                    }
                }
            }

            if !session.recentBookmarks.isEmpty {
                Section("Recents") {
                    ForEach(session.recentBookmarks) { recent in
                        Button {
                            session.openBookmark(recent)
                            if sizeClass == .compact {
                                showDocument = true
                            }
                        } label: {
                            Label(recent.name, systemImage: "clock")
                        }
                        .foregroundStyle(.primary)
                    }
                    .onDelete { offsets in
                        for index in offsets {
                            session.removeRecent(session.recentBookmarks[index])
                        }
                    }
                }
            }
        }
        .navigationTitle("Soda")
    }

    @ViewBuilder
    private var detailContent: some View {
        if session.currentFile != nil {
            MobileReaderView(session: session)
        } else {
            ContentUnavailableView {
                Label("No Document Open", systemImage: "doc.text")
            } description: {
                Text("Open a Markdown file or folder from Files, iCloud Drive, Working Copy, or Obsidian.")
            } actions: {
                Button("Open File…") {
                    showFileImporter = true
                }
                .buttonStyle(.borderedProminent)
                Button("Open Folder…") {
                    showFolderImporter = true
                }
                .buttonStyle(.bordered)
            }
        }
    }

    private func openAndPresent(_ url: URL) {
        session.open(url)
        if session.currentFile != nil, sizeClass == .compact {
            showDocument = true
        }
    }
}
