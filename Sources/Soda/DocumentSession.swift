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
    private(set) var parseRevision: UInt64 = 0
    private(set) var lastSavedRevision: UInt64 = 0
    var lastChange: ChangeSet?
    var loadError: String?
    var recentFiles: [URL] = []

    private var watcher: FileWatcher?
    private var loadGeneration: UInt64 = 0
    private var loadTask: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    private var writeTask: Task<Void, Never>?
    private var scannedFolder: URL?
    private var pendingWrites: [URL: Int] = [:]
    private var reloadAfterWrites: Set<URL> = []
    private static let recentKey = AppSettings.recentFiles

    init() {
        loadRecentsAsync()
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
            parseRevision &+= 1
            lastChange = nil
            loadError = nil
            scannedFolder = nil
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
        loadGeneration &+= 1
        let generation = loadGeneration
        rawSource = updated
        loadError = nil

        // Parse off @MainActor so toggling checkboxes or editing comments never stalls the UI on large files.
        loadTask = Task { [weak self] in
            let nextParsed = await Self.runOffMain(priority: .userInitiated) {
                ParsedMarkdown.parse(updated)
            }
            guard !Task.isCancelled, let self, self.loadGeneration == generation, self.currentFile == file else { return }
            self.parsed = nextParsed
            self.parseRevision &+= 1
        }

        pendingWrites[file, default: 0] += 1
        let previousWrite = writeTask
        writeTask = Task { [weak self] in
            await previousWrite?.value
            var writeError: Error?
            do {
                try await FileWriteQueue.shared.write(updated, to: file)
            } catch {
                writeError = error
            }
            guard let self else { return }
            let remaining = (self.pendingWrites[file] ?? 1) - 1
            if remaining <= 0 {
                self.pendingWrites.removeValue(forKey: file)
            } else {
                self.pendingWrites[file] = remaining
            }

            if let writeError {
                self.reloadAfterWrites.remove(file)
                if self.currentFile == file {
                    let message = "\(errorPrefix): \(writeError.localizedDescription)"
                    // Re-sync UI with disk on write failure while keeping the error banner visible.
                    self.loadFileContents(file, forceParse: true, preservedError: message)
                }
                return
            }

            if self.currentFile == file {
                self.lastSavedRevision &+= 1
            }

            if remaining <= 0, self.reloadAfterWrites.remove(file) != nil, self.currentFile == file {
                self.loadFileContents(file, forceParse: false)
            }
        }
    }

    func refreshFolder() {
        guard let root = rootFolder else { return }
        scannedFolder = nil
        scanFolder(root, openInitialFile: false)
    }

    func ensureFolderScanned() {
        guard let root = rootFolder, scannedFolder != root, scanTask == nil else { return }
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
            if rootFolder != parent {
                rootFolder = parent
                folderEntries = []
                scannedFolder = nil
                scanTask?.cancel()
                scanTask = nil
            }
        }
        recordRecent(file)
        loadFileContents(file, forceParse: true)
        startWatching(file)
    }

    private func scanFolder(_ directory: URL, openInitialFile: Bool) {
        scanTask?.cancel()
        scanTask = Task { [weak self] in
            let (entries, initial) = await Self.runOffMain(priority: .utility) {
                let entries = FolderScanner.scan(directory: directory)
                let initial = openInitialFile ? Self.pickInitialFile(in: entries) : nil
                return (entries, initial)
            }
            guard !Task.isCancelled, let self, self.rootFolder == directory else { return }
            self.scanTask = nil
            self.scannedFolder = directory
            self.folderEntries = entries
            if openInitialFile, self.currentFile == nil, let initial {
                self.openFile(initial, keepRootFolder: true)
            }
        }
    }

    private func loadFileContents(_ file: URL, forceParse: Bool, preservedError: String? = nil) {
        loadTask?.cancel()
        loadGeneration &+= 1
        let generation = loadGeneration
        let expectedSource = forceParse ? nil : rawSource
        let previousBlocks = forceParse ? [] : parsed.blocks

        loadTask = Task { [weak self] in
            let result: Result<(String, ParsedMarkdown, [String])?, Error> = await Self.runOffMain(priority: .userInitiated) {
                do {
                    guard !Task.isCancelled else { return .success(nil) }
                    let text = try String(contentsOf: file, encoding: .utf8)
                    if let expectedSource, text == expectedSource {
                        return .success(nil)
                    }
                    guard !Task.isCancelled else { return .success(nil) }
                    let nextParsed = ParsedMarkdown.parse(text)
                    guard !Task.isCancelled else { return .success(nil) }
                    let changedIDs = forceParse ? [] : BlockDiff.changedIDs(old: previousBlocks, new: nextParsed.blocks)
                    return .success((text, nextParsed, changedIDs))
                } catch {
                    return .failure(error)
                }
            }

            guard !Task.isCancelled,
                  let self,
                  self.loadGeneration == generation,
                  self.currentFile == file else { return }

            switch result {
            case .success(let loaded):
                guard let (text, nextParsed, changedIDs) = loaded else { return }
                self.rawSource = text
                self.parsed = nextParsed
                self.parseRevision &+= 1
                self.loadError = preservedError
                if !forceParse {
                    self.lastChange = ChangeSet(changedIDs: changedIDs)
                }
            case .failure(let error):
                self.loadError = preservedError ?? "Unable to read \(file.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }

    nonisolated private static func runOffMain<T: Sendable>(
        priority: TaskPriority,
        operation: @escaping @Sendable () -> T
    ) async -> T {
        let worker = Task.detached(priority: priority, operation: operation)
        return await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    private func startWatching(_ file: URL) {
        watcher?.stop()
        let newWatcher = FileWatcher(url: file) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.currentFile == file else { return }
                if (self.pendingWrites[file] ?? 0) > 0 {
                    self.reloadAfterWrites.insert(file)
                    return
                }
                self.loadFileContents(file, forceParse: false)
            }
        }
        watcher = newWatcher
        newWatcher.start()
    }

    nonisolated private static func pickInitialFile(in entries: [FolderEntry]) -> URL? {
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

    nonisolated private static func isOKFBundleIndex(_ url: URL) -> Bool {
        // Read only the leading frontmatter prefix instead of loading a potentially large index.md.
        guard let handle = try? FileHandle(forReadingFrom: url),
              let data = try? handle.read(upToCount: 64 * 1024),
              !data.isEmpty else {
            return false
        }
        try? handle.close()
        let text = String(decoding: data, as: UTF8.self)
        guard let frontmatter = Frontmatter.split(text).frontmatter,
              let okf = OKFMetadata.parse(from: frontmatter) else {
            return false
        }
        return okf.isBundle
    }

    private func loadRecentsAsync() {
        let paths = UserDefaults.standard.stringArray(forKey: Self.recentKey) ?? []
        let urls = paths.map { URL(fileURLWithPath: $0, isDirectory: false) }
        recentFiles = urls
        guard !urls.isEmpty else { return }
        Task { [weak self] in
            let existing = await Self.runOffMain(priority: .utility) {
                urls.filter { FileManager.default.fileExists(atPath: $0.path) }
            }
            guard let self, self.recentFiles == urls else { return }
            self.recentFiles = existing
        }
    }

    private func recordRecent(_ canonical: URL) {
        var updated = recentFiles.filter { $0.path != canonical.path }
        updated.insert(canonical, at: 0)
        if updated.count > 8 {
            updated = Array(updated.prefix(8))
        }
        recentFiles = updated
        UserDefaults.standard.set(updated.map(\.path), forKey: Self.recentKey)
    }
}
