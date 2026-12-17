import Foundation
import Observation
import SodaCore

@MainActor
@Observable
final class DocumentSession {
    var currentFile: URL?
    var rootFolder: URL?
    var folderEntries: [FolderEntry] = []
    var rawSource: String = ""
    var parsed: ParsedMarkdown = ParsedMarkdown(blocks: [], outline: [])
    var lastChange: ChangeSet?
    var loadError: String?
    var recentFiles: [URL] = []

    private var watcher: FileWatcher?
    private var loadGeneration: UInt64 = 0
    private var loadTask: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    private var writeTask: Task<Void, Never>?
    private var pendingWrites = 0
    private var reloadAfterWrites = false
    private static let recentKey = AppSettings.recentFiles

    init() {
        loadRecents()
    }

    var windowTitle: String {
        if let file = currentFile {
            return file.lastPathComponent
        }
        if let folder = rootFolder {
            return folder.lastPathComponent
        }
        return "Soda"
    }

    var baseDirectory: URL? {
        currentFile?.deletingLastPathComponent() ?? rootFolder
    }

    /// Opens either a single Markdown file or a folder containing Markdown files.
    /// Returns `true` if a folder was opened (so the UI can reveal the sidebar).
    @discardableResult
    func open(_ url: URL) -> Bool {
        let standardized = OpenTarget.canonical(url)
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: standardized.path, isDirectory: &isDir) else {
            loadError = "File not found: \(standardized.path)"
            return false
        }

        if isDir.boolValue {
            rootFolder = standardized
            folderEntries = []
            stopWatching()
            loadTask?.cancel()
            loadTask = nil
            loadGeneration &+= 1
            currentFile = nil
            rawSource = ""
            parsed = ParsedMarkdown(blocks: [], outline: [])
            lastChange = nil
            loadError = nil
            scanFolder(standardized, openInitialFile: true)
            return true
        } else {
            openFile(standardized, keepRootFolder: false)
            return false
        }
    }

    func selectSidebarFile(_ url: URL) {
        openFile(OpenTarget.canonical(url), keepRootFolder: true)
    }

    func toggleCheckbox(atLine line: Int) {
        guard let updated = TaskToggler.toggleCheckbox(in: rawSource, atLine: line) else { return }
        applyInlineEdit(updated, errorPrefix: "Could not save checkbox change")
    }

    func applyInlineEdit(_ updated: String, errorPrefix: String) {
        guard let file = currentFile else { return }
        loadTask?.cancel()
        loadTask = nil
        loadGeneration &+= 1
        rawSource = updated
        parsed = ParsedMarkdown.parse(updated)
        loadError = nil

        pendingWrites += 1
        let previousWrite = writeTask
        writeTask = Task { [weak self] in
            await previousWrite?.value
            do {
                try await FileWriteQueue.shared.write(updated, to: file)
            } catch {
                if let self, self.currentFile == file {
                    self.loadError = "\(errorPrefix): \(error.localizedDescription)"
                }
            }
            guard let self else { return }
            self.pendingWrites -= 1
            if self.pendingWrites == 0, self.reloadAfterWrites {
                self.reloadAfterWrites = false
                if let current = self.currentFile {
                    self.loadFileContents(current, forceParse: false)
                }
            }
        }
    }

    func refreshFolder() {
        guard let root = rootFolder else { return }
        scanFolder(root, openInitialFile: false)
    }

    func stopWatching() {
        watcher?.stop()
        watcher = nil
    }

    private func openFile(_ file: URL, keepRootFolder: Bool) {
        currentFile = file
        lastChange = nil
        if !keepRootFolder || rootFolder == nil {
            let parent = file.deletingLastPathComponent()
            rootFolder = parent
            scanFolder(parent, openInitialFile: false)
        }
        recordRecent(file)
        loadFileContents(file, forceParse: true)
        startWatching(file)
    }

    private func scanFolder(_ directory: URL, openInitialFile: Bool) {
        scanTask?.cancel()
        scanTask = Task { [weak self] in
            let entries = await Task.detached(priority: .utility) {
                FolderScanner.scan(directory: directory)
            }.value
            guard !Task.isCancelled, let self, self.rootFolder == directory else { return }
            self.folderEntries = entries
            if openInitialFile, self.currentFile == nil, let initial = self.pickInitialFile(in: entries) {
                self.openFile(initial, keepRootFolder: true)
            }
        }
    }

    private func loadFileContents(_ file: URL, forceParse: Bool) {
        loadTask?.cancel()
        loadGeneration &+= 1
        let generation = loadGeneration
        let expectedSource = forceParse ? nil : rawSource
        let previousBlocks = forceParse ? [] : parsed.blocks

        loadTask = Task { [weak self] in
            let result: Result<(String, ParsedMarkdown, [String])?, Error> = await Task.detached(priority: .userInitiated) {
                do {
                    let text = try String(contentsOf: file, encoding: .utf8)
                    if let expectedSource, text == expectedSource {
                        return .success(nil)
                    }
                    let nextParsed = ParsedMarkdown.parse(text)
                    let changedIDs = forceParse ? [] : BlockDiff.changedIDs(old: previousBlocks, new: nextParsed.blocks)
                    return .success((text, nextParsed, changedIDs))
                } catch {
                    return .failure(error)
                }
            }.value

            guard !Task.isCancelled,
                  let self,
                  self.loadGeneration == generation,
                  self.currentFile == file else { return }

            switch result {
            case .success(let loaded):
                guard let (text, nextParsed, changedIDs) = loaded else { return }
                self.rawSource = text
                self.parsed = nextParsed
                self.loadError = nil
                if !forceParse {
                    self.lastChange = ChangeSet(changedIDs: changedIDs)
                }
            case .failure(let error):
                self.loadError = "Unable to read \(file.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }

    private func startWatching(_ file: URL) {
        watcher?.stop()
        let newWatcher = FileWatcher(url: file) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.currentFile == file else { return }
                if self.pendingWrites > 0 {
                    self.reloadAfterWrites = true
                    return
                }
                self.loadFileContents(file, forceParse: false)
            }
        }
        watcher = newWatcher
        newWatcher.start()
    }

    private func pickInitialFile(in entries: [FolderEntry]) -> URL? {
        if let index = entries.first(where: { !$0.isDirectory && $0.name.lowercased() == "index.md" }),
           isOKFBundleIndex(index.url) {
            return index.url
        }
        if let readme = entries.first(where: { !$0.isDirectory && $0.name.lowercased() == "readme.md" }) {
            return readme.url
        }
        for entry in entries {
            if !entry.isDirectory {
                return entry.url
            }
            if let children = entry.children, let nested = pickInitialFile(in: children) {
                return nested
            }
        }
        return nil
    }

    private func isOKFBundleIndex(_ url: URL) -> Bool {
        guard let text = try? String(contentsOf: url, encoding: .utf8),
              let frontmatter = Frontmatter.split(text).frontmatter,
              let okf = OKFMetadata.parse(from: frontmatter) else {
            return false
        }
        return okf.isBundle
    }

    private func loadRecents() {
        let paths = UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? []
        recentFiles = paths
            .map { URL(fileURLWithPath: $0) }
            .filter { FileManager.default.fileExists(atPath: $0.path) }
    }

    private func recordRecent(_ url: URL) {
        loadRecents()
        let canonical = OpenTarget.canonical(url)
        var updated = recentFiles.filter { OpenTarget.canonical($0) != canonical }
        updated.insert(canonical, at: 0)
        if updated.count > 8 {
            updated = Array(updated.prefix(8))
        }
        recentFiles = updated
        UserDefaults.standard.set(updated.map(\.path), forKey: Self.recentKey)
    }
}
