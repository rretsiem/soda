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
            folderEntries = FolderScanner.scan(directory: standardized)
            if let initial = pickInitialFile(in: folderEntries) {
                openFile(initial, keepRootFolder: true)
            } else {
                stopWatching()
                currentFile = nil
                rawSource = ""
                parsed = ParsedMarkdown(blocks: [], outline: [])
                lastChange = nil
                loadError = nil
            }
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
        do {
            try updated.write(to: file, atomically: true, encoding: .utf8)
            rawSource = updated
            parsed = ParsedMarkdown.parse(updated)
            loadError = nil
        } catch {
            loadError = "\(errorPrefix): \(error.localizedDescription)"
        }
    }

    func refreshFolder() {
        guard let root = rootFolder else { return }
        folderEntries = FolderScanner.scan(directory: root)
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
            folderEntries = FolderScanner.scan(directory: parent)
        }
        recordRecent(file)
        loadFileContents(file, forceParse: true)
        startWatching(file)
    }

    private func loadFileContents(_ file: URL, forceParse: Bool) {
        do {
            let text = try String(contentsOf: file, encoding: .utf8)
            guard forceParse || text != rawSource else { return }
            let previousBlocks = parsed.blocks
            let nextParsed = ParsedMarkdown.parse(text)
            rawSource = text
            parsed = nextParsed
            loadError = nil
            if !forceParse {
                lastChange = ChangeSet(
                    changedIDs: BlockDiff.changedIDs(old: previousBlocks, new: nextParsed.blocks)
                )
            }
        } catch {
            loadError = "Unable to read \(file.lastPathComponent): \(error.localizedDescription)"
        }
    }

    private func startWatching(_ file: URL) {
        watcher?.stop()
        let newWatcher = FileWatcher(url: file) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.currentFile == file else { return }
                self.loadFileContents(file, forceParse: false)
            }
        }
        watcher = newWatcher
        newWatcher.start()
    }

    private func pickInitialFile(in entries: [FolderEntry]) -> URL? {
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
