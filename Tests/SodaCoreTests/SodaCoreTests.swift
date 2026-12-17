import Foundation
import os
import SodaCore
import Testing

@Suite("SodaCore")
struct SodaCoreTests {
    @Test("Parses headings, duplicate slugs, tasks, tables, and code blocks")
    func parsesMarkdownDocument() {
        let md = """
        # Soda

        ## Notes

        - [ ] Ship v1
        - [x] Ditch Electron

        ## Notes

        ```swift
        let fast = true
        ```

        | Engine | RAM |
        | :--- | ---: |
        | Native | 25 MB |
        """

        let parsed = ParsedMarkdown.parse(md)

        #expect(parsed.outline.map(\.title) == ["Soda", "Notes", "Notes"])
        #expect(parsed.outline.map(\.id) == ["soda", "notes", "notes-1"])
        #expect(parsed.outline.map(\.level) == [1, 2, 2])

        guard case .list(_, false, 1, let items) = parsed.blocks[2] else {
            Issue.record("Expected unordered task list at index 2")
            return
        }
        #expect(items.count == 2)
        #expect(items[0].checkbox == TaskCheckbox(isChecked: false, sourceLine: 5))
        #expect(items[1].checkbox == TaskCheckbox(isChecked: true, sourceLine: 6))

        guard case .codeBlock(_, let lang, let code) = parsed.blocks[4] else {
            Issue.record("Expected code block at index 4")
            return
        }
        #expect(lang == "swift")
        #expect(code == "let fast = true")

        guard case .table(_, let headers, let alignments, let rows) = parsed.blocks[5] else {
            Issue.record("Expected table at index 5")
            return
        }
        #expect(headers.count == 2)
        #expect(alignments == [.leading, .trailing])
        #expect(rows.count == 1)
    }

    @Test("Toggles task checkboxes in place while preserving line endings and non-task lines")
    func togglesCheckboxesSafely() {
        let source = "# Todo\r\n- [ ] First\r\n  * [X] Nested\r\n> - [x] Quoted\r\n- Plain item\r\n"

        let step1 = TaskToggler.toggleCheckbox(in: source, atLine: 2)
        #expect(step1 == "# Todo\r\n- [x] First\r\n  * [X] Nested\r\n> - [x] Quoted\r\n- Plain item\r\n")

        let step2 = TaskToggler.toggleCheckbox(in: step1!, atLine: 3)
        #expect(step2 == "# Todo\r\n- [x] First\r\n  * [ ] Nested\r\n> - [x] Quoted\r\n- Plain item\r\n")

        let step3 = TaskToggler.toggleCheckbox(in: step2!, atLine: 4)
        #expect(step3 == "# Todo\r\n- [x] First\r\n  * [ ] Nested\r\n> - [ ] Quoted\r\n- Plain item\r\n")

        #expect(TaskToggler.toggleCheckbox(in: source, atLine: 5) == nil)
        #expect(TaskToggler.toggleCheckbox(in: source, atLine: 99) == nil)
        #expect(TaskToggler.toggleCheckbox(in: source, atLine: 0) == nil)
    }

    @Test("FileWatcher detects atomic writes on disk")
    func fileWatcherDetectsAtomicSave() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("soda-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appendingPathComponent("notes.md")
        try "initial".write(to: file, atomically: true, encoding: .utf8)

        let triggered = AsyncFlag()
        let watcher = FileWatcher(url: file) {
            Task { await triggered.signal() }
        }
        watcher.start()
        defer { watcher.stop() }

        try await Task.sleep(for: .milliseconds(100))
        try "updated atomically".write(to: file, atomically: true, encoding: .utf8)

        let didFire = await triggered.wait(timeout: .seconds(2))
        #expect(didFire)
    }

    @Test("FileWatcher can be stopped twice, stopped inside onChange, and released on its queue")
    func fileWatcherStopAndReleaseSafety() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("soda-stop-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appendingPathComponent("notes.md")
        try "initial".write(to: file, atomically: true, encoding: .utf8)

        let stopped = AsyncFlag()
        let watcherRef = OSAllocatedUnfairLock<FileWatcher?>(initialState: nil)
        defer { watcherRef.withLock { $0 }?.stop() }

        do {
            let watcher = FileWatcher(url: file) {
                let current = watcherRef.withLock { $0 }
                current?.stop()
                current?.stop()
                watcherRef.withLock { $0 = nil }
                Task { await stopped.signal() }
            }
            watcherRef.withLock { $0 = watcher }
            watcher.start()
        }

        try await Task.sleep(for: .milliseconds(100))
        try "changed".write(to: file, atomically: true, encoding: .utf8)

        let didStop = await stopped.wait(timeout: .seconds(2))
        #expect(didStop)

        let idle = FileWatcher(url: file) {}
        idle.start()
        idle.stop()
        idle.stop()
    }

    @Test("FolderScanner returns Markdown files and prunes ignored or empty folders")
    func folderScannerFiltersEntries() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("soda-scan-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        try "# Root".write(to: dir.appendingPathComponent("README.md"), atomically: true, encoding: .utf8)
        try "ignore".write(to: dir.appendingPathComponent("notes.txt"), atomically: true, encoding: .utf8)

        let docs = dir.appendingPathComponent("docs")
        try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
        try "# Guide".write(to: docs.appendingPathComponent("guide.md"), atomically: true, encoding: .utf8)

        let emptyDir = dir.appendingPathComponent("empty")
        try FileManager.default.createDirectory(at: emptyDir, withIntermediateDirectories: true)

        let gitDir = dir.appendingPathComponent(".git")
        try FileManager.default.createDirectory(at: gitDir, withIntermediateDirectories: true)
        try "# Ignored".write(to: gitDir.appendingPathComponent("HEAD.md"), atomically: true, encoding: .utf8)

        let entries = FolderScanner.scan(directory: dir)
        #expect(entries.map(\.name) == ["docs", "README.md"])
        #expect(entries[0].children?.map(\.name) == ["guide.md"])
    }

    @Test("SyntaxHighlighter preserves exact text and tags keywords, strings, comments, and diffs")
    func syntaxHighlighterCoversCommonLanguagesAndDiffs() {
        let swift = "let name = \"Soda\" // fast\n"
        let swiftTokens = SyntaxHighlighter.highlight(swift, language: "swift")
        #expect(swiftTokens.map(\.text).joined() == swift)
        #expect(swiftTokens.contains(SyntaxToken(text: "let", kind: .keyword)))
        #expect(swiftTokens.contains(SyntaxToken(text: "\"Soda\"", kind: .string)))
        #expect(swiftTokens.contains(SyntaxToken(text: "// fast", kind: .comment)))

        // Keywords inside comments or strings must not be tokenized as keywords.
        let guarded = "// let return\n\"if else\""
        let guardedTokens = SyntaxHighlighter.highlight(guarded, language: "swift")
        #expect(!guardedTokens.contains(where: { $0.kind == .keyword }))

        let diff = "--- a/file.md\n+++ b/file.md\n@@ -1,2 +1,2 @@\n-old\n+new\n same"
        let diffTokens = SyntaxHighlighter.highlight(diff, language: "diff")
        #expect(diffTokens.map(\.kind) == [.diffMeta, .diffMeta, .diffHunk, .diffRemoved, .diffAdded, .plain])
        #expect(diffTokens.map(\.text).joined() == diff)

        let unknown = "plain text 123"
        #expect(SyntaxHighlighter.highlight(unknown, language: "unknown") == [SyntaxToken(text: unknown, kind: .plain)])
    }
}

private actor AsyncFlag {
    private var isSet = false
    private var waiters: [CheckedContinuation<Bool, Never>] = []

    func signal() {
        guard !isSet else { return }
        isSet = true
        for waiter in waiters {
            waiter.resume(returning: true)
        }
        waiters.removeAll()
    }

    func wait(timeout: Duration) async -> Bool {
        if isSet { return true }
        return await withTaskGroup(of: Bool.self) { group in
            group.addTask {
                await withCheckedContinuation { cont in
                    Task { await self.addWaiter(cont) }
                }
            }
            group.addTask {
                try? await Task.sleep(for: timeout)
                return false
            }
            let first = await group.next() ?? false
            group.cancelAll()
            return first
        }
    }

    private func addWaiter(_ cont: CheckedContinuation<Bool, Never>) {
        if isSet {
            cont.resume(returning: true)
        } else {
            waiters.append(cont)
        }
    }
}
