import Foundation
import Observation
import SodaCore

struct SavedBookmark: Identifiable, Equatable {
    let id: String
    let name: String
    let data: Data
}

/// Coordinates NSFilePresenter callbacks so external edits (e.g. iCloud Drive, Working Copy,
/// Obsidian) trigger live reloads inside the iOS/iPadOS sandbox.
private final class CoordinatedFilePresenter: NSObject, NSFilePresenter, @unchecked Sendable {
    let presentedItemURL: URL?
    let presentedItemOperationQueue: OperationQueue
    private let onChange: @Sendable () -> Void

    init(url: URL, onChange: @escaping @Sendable () -> Void) {
        self.presentedItemURL = url
        let queue = OperationQueue()
        queue.name = "com.stratinator.soda.filepresenter"
        queue.maxConcurrentOperationCount = 1
        self.presentedItemOperationQueue = queue
        self.onChange = onChange
        super.init()
    }

    func presentedItemDidChange() {
        onChange()
    }
}

@MainActor
@Observable
final class MobileDocumentSession {
    var currentFile: URL?
    var rootFolder: URL?
    var folderEntries: [FolderEntry] = []
    var rawSource: String = ""
    var parsed: ParsedMarkdown = ParsedMarkdown(blocks: [], outline: [])
    var comments: [ReviewComment] = []
    var commentsByBlock: [String: [ReviewComment]] = [:]
    var wordCount: Int = 0
    var modifiedDate: Date?
    var parseRevision: UInt64 = 0
    var loadError: String?
    var hasFolderAccess = false
    var recentBookmarks: [SavedBookmark] = []
    var pinnedFolders: [SavedBookmark] = []

    private static let recentsKey = "soda.mobile.recentBookmarks"
    private static let pinnedFoldersKey = "soda.mobile.pinnedFolders"

    private var activeFileScope: URL?
    private var activeFolderScope: URL?
    private var presenter: CoordinatedFilePresenter?
    private var loadTask: Task<Void, Never>?
    private var scanTask: Task<Void, Never>?
    private var loadGeneration: UInt64 = 0
    private var isWriting = false
    private var reloadAfterWrite = false

    init() {
        recentBookmarks = loadBookmarks(forKey: Self.recentsKey)
        pinnedFolders = loadBookmarks(forKey: Self.pinnedFoldersKey)
    }

    var title: String {
        currentFile?.lastPathComponent ?? rootFolder?.lastPathComponent ?? "Soda"
    }

    var baseDirectory: URL? {
        guard hasFolderAccess else { return nil }
        return currentFile?.deletingLastPathComponent() ?? rootFolder
    }

    func open(_ url: URL) {
        let isScoped = url.startAccessingSecurityScopedResource()
        let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false

        if isDir {
            releaseFolderScope()
            activeFolderScope = isScoped ? url : nil
            rootFolder = url
            hasFolderAccess = true
            folderEntries = []
            loadError = nil
            saveBookmark(url, key: Self.pinnedFoldersKey, into: &pinnedFolders, limit: 12)
            scanFolder(url)
        } else {
            // Keep folder scope if opening a file inside an already-granted folder so sibling images/links work.
            let insideFolder = rootFolder.map { url.path.hasPrefix($0.path + "/") } ?? false
            releaseFileScope()
            if !insideFolder {
                activeFileScope = isScoped ? url : nil
                hasFolderAccess = false
            } else {
                if isScoped { url.stopAccessingSecurityScopedResource() }
                hasFolderAccess = true
            }
            currentFile = url
            loadError = nil
            saveBookmark(url, key: Self.recentsKey, into: &recentBookmarks, limit: 12)
            loadFile(url, forceParse: true)
            startPresenting(url)
        }
    }

    func openBookmark(_ bookmark: SavedBookmark) {
        var isStale = false
        guard let url = try? URL(
            resolvingBookmarkData: bookmark.data,
            options: [],
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        ) else {
            loadError = "Could not reopen \(bookmark.name). Please select it again from Files."
            return
        }
        open(url)
    }

    func removePinnedFolder(_ bookmark: SavedBookmark) {
        pinnedFolders.removeAll { $0.id == bookmark.id }
        persistBookmarks(pinnedFolders, forKey: Self.pinnedFoldersKey)
    }

    func removeRecent(_ bookmark: SavedBookmark) {
        recentBookmarks.removeAll { $0.id == bookmark.id }
        persistBookmarks(recentBookmarks, forKey: Self.recentsKey)
    }

    func closeDocument() {
        stopPresenting()
        releaseFileScope()
        loadTask?.cancel()
        loadTask = nil
        currentFile = nil
        rawSource = ""
        parsed = ParsedMarkdown(blocks: [], outline: [])
        comments = []
        commentsByBlock = [:]
        wordCount = 0
        modifiedDate = nil
        parseRevision &+= 1
        loadError = nil
    }

    func toggleCheckbox(atLine line: Int) {
        guard let updated = TaskToggler.toggleCheckbox(in: rawSource, atLine: line) else { return }
        applyInlineEdit(updated, errorPrefix: "Could not save checkbox")
    }

    func addComment(_ text: String, for blockID: String) {
        guard let blockRange = parsed.sourceLines[blockID] else { return }
        let insertionLine = (commentsByBlock[blockID]?.last?.lineRange.upperBound) ?? blockRange.upperBound
        guard let updated = ReviewComments.insert(comment: text, afterLine: insertionLine, in: rawSource) else { return }
        applyInlineEdit(updated, errorPrefix: "Could not save comment")
    }

    func updateComment(_ comment: ReviewComment, text: String) {
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            resolveComment(comment)
            return
        }
        guard let updated = ReviewComments.update(comment: comment, newText: text, in: rawSource) else {
            loadError = "That comment changed on disk. Please reopen it to edit."
            return
        }
        applyInlineEdit(updated, errorPrefix: "Could not update comment")
    }

    func resolveComment(_ comment: ReviewComment) {
        guard let updated = ReviewComments.remove(comment: comment, in: rawSource) else {
            loadError = "That comment changed on disk. Please refresh before resolving."
            return
        }
        applyInlineEdit(updated, errorPrefix: "Could not remove comment")
    }

    func formattedFeedback() -> String {
        guard let file = currentFile, !comments.isEmpty else { return "" }
        return ReviewFeedback.format(
            fileName: file.lastPathComponent,
            path: file.path,
            comments: comments,
            sourceLines: parsed.sourceLines,
            source: rawSource
        )
    }

    // MARK: - Coordinated I/O

    private func applyInlineEdit(_ updated: String, errorPrefix: String) {
        guard let file = currentFile else { return }
        loadTask?.cancel()
        loadGeneration &+= 1
        let generation = loadGeneration
        rawSource = updated
        loadError = nil
        isWriting = true

        Task { [weak self] in
            let analysis = await Self.runOffMain {
                Self.analyze(updated)
            }
            if let self, self.loadGeneration == generation, self.currentFile == file {
                self.applyAnalysis(analysis)
            }

            let writeError = await Self.runOffMain { () -> String? in
                var coordinatorError: NSError?
                var innerError: Error?
                let coordinator = NSFileCoordinator(filePresenter: nil)
                coordinator.coordinate(writingItemAt: file, options: .forReplacing, error: &coordinatorError) { targetURL in
                    do {
                        try updated.write(to: targetURL, atomically: true, encoding: .utf8)
                    } catch {
                        innerError = error
                    }
                }
                return (innerError ?? coordinatorError)?.localizedDescription
            }

            guard let self else { return }
            self.isWriting = false
            if let writeError, self.currentFile == file {
                self.loadFile(file, forceParse: true, preservedError: "\(errorPrefix): \(writeError)")
                return
            }
            if self.currentFile == file {
                self.modifiedDate = Date()
            }
            if self.reloadAfterWrite, self.currentFile == file {
                self.reloadAfterWrite = false
                self.loadFile(file, forceParse: false)
            }
        }
    }

    private func loadFile(_ file: URL, forceParse: Bool, preservedError: String? = nil) {
        loadTask?.cancel()
        loadGeneration &+= 1
        let generation = loadGeneration
        let expected = forceParse ? nil : rawSource

        loadTask = Task { [weak self] in
            let outcome = await Self.runOffMain { () -> Result<(String, Analysis, Date?)?, Error> in
                var coordinatorError: NSError?
                var result: Result<(String, Analysis, Date?)?, Error> = .success(nil)
                let coordinator = NSFileCoordinator(filePresenter: nil)
                coordinator.coordinate(readingItemAt: file, options: [], error: &coordinatorError) { readURL in
                    do {
                        let text = try String(contentsOf: readURL, encoding: .utf8)
                        if let expected, text == expected {
                            return
                        }
                        let analysis = Self.analyze(text)
                        var refreshed = readURL
                        refreshed.removeCachedResourceValue(forKey: .contentModificationDateKey)
                        let modified = try? refreshed.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
                        result = .success((text, analysis, modified))
                    } catch {
                        result = .failure(error)
                    }
                }
                if let coordinatorError {
                    return .failure(coordinatorError)
                }
                return result
            }

            guard !Task.isCancelled, let self, self.loadGeneration == generation, self.currentFile == file else { return }
            switch outcome {
            case .success(let payload):
                guard let (text, analysis, modified) = payload else { return }
                self.rawSource = text
                self.applyAnalysis(analysis)
                self.modifiedDate = modified
                self.loadError = preservedError
            case .failure(let error):
                self.loadError = preservedError ?? "Unable to read \(file.lastPathComponent): \(error.localizedDescription)"
            }
        }
    }

    private func scanFolder(_ folder: URL) {
        scanTask?.cancel()
        scanTask = Task { [weak self] in
            let entries = await Self.runOffMain(priority: .utility) {
                FolderScanner.scan(directory: folder)
            }
            guard !Task.isCancelled, let self, self.rootFolder == folder else { return }
            self.folderEntries = entries
        }
    }

    private struct Analysis: Sendable {
        let parsed: ParsedMarkdown
        let comments: [ReviewComment]
        let wordCount: Int
    }

    nonisolated private static func analyze(_ source: String) -> Analysis {
        let parsed = ParsedMarkdown.parse(source)
        let comments = ReviewComments.extract(from: source, sourceLines: parsed.sourceLines)
        let (_, body) = Frontmatter.split(source)
        return Analysis(parsed: parsed, comments: comments, wordCount: WordCount.count(body))
    }

    private func applyAnalysis(_ analysis: Analysis) {
        parsed = analysis.parsed
        comments = analysis.comments
        commentsByBlock = Dictionary(grouping: analysis.comments.compactMap { comment -> (String, ReviewComment)? in
            guard let blockID = comment.blockID else { return nil }
            return (blockID, comment)
        }, by: \.0).mapValues { $0.map(\.1) }
        parseRevision &+= 1
        wordCount = analysis.wordCount
    }

    private func startPresenting(_ file: URL) {
        stopPresenting()
        let next = CoordinatedFilePresenter(url: file) { [weak self] in
            Task { @MainActor [weak self] in
                guard let self, self.currentFile == file else { return }
                if self.isWriting {
                    self.reloadAfterWrite = true
                    return
                }
                self.loadFile(file, forceParse: false)
            }
        }
        NSFileCoordinator.addFilePresenter(next)
        presenter = next
    }

    private func stopPresenting() {
        if let presenter {
            NSFileCoordinator.removeFilePresenter(presenter)
            self.presenter = nil
        }
    }

    private func releaseFileScope() {
        activeFileScope?.stopAccessingSecurityScopedResource()
        activeFileScope = nil
    }

    private func releaseFolderScope() {
        activeFolderScope?.stopAccessingSecurityScopedResource()
        activeFolderScope = nil
    }

    // MARK: - Bookmarks

    private func saveBookmark(_ url: URL, key: String, into list: inout [SavedBookmark], limit: Int) {
        guard let data = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) else {
            return
        }
        let id = url.standardizedFileURL.path
        let entry = SavedBookmark(id: id, name: url.lastPathComponent, data: data)
        list.removeAll { $0.id == id }
        list.insert(entry, at: 0)
        if list.count > limit {
            list = Array(list.prefix(limit))
        }
        persistBookmarks(list, forKey: key)
    }

    private func loadBookmarks(forKey key: String) -> [SavedBookmark] {
        guard let raw = UserDefaults.standard.array(forKey: key) as? [[String: Any]] else { return [] }
        return raw.compactMap { item in
            guard let id = item["id"] as? String,
                  let name = item["name"] as? String,
                  let data = item["data"] as? Data else { return nil }
            return SavedBookmark(id: id, name: name, data: data)
        }
    }

    private func persistBookmarks(_ list: [SavedBookmark], forKey key: String) {
        let raw = list.map { ["id": $0.id, "name": $0.name, "data": $0.data] as [String: Any] }
        UserDefaults.standard.set(raw, forKey: key)
    }

    nonisolated private static func runOffMain<T: Sendable>(
        priority: TaskPriority = .userInitiated,
        operation: @escaping @Sendable () -> T
    ) async -> T {
        let worker = Task.detached(priority: priority, operation: operation)
        return await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }
    }
}
