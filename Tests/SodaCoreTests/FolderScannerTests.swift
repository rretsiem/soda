import Foundation
import SodaCore
import Testing

@Suite("FolderScanner")
struct FolderScannerTests {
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
}
