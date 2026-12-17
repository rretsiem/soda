import Darwin
import Foundation
import SodaCore
import Testing

@Suite("OpenTarget")
struct OpenTargetTests {
    @Test("canonical resolves symlinks and parent-directory segments")
    func canonicalResolvesSymlinkAndDotDot() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent("soda-opentarget-\(UUID().uuidString)")
        let realDir = base.appendingPathComponent("real")
        let nestedDir = realDir.appendingPathComponent("nested")
        let linkDir = base.appendingPathComponent("link")
        try fm.createDirectory(at: nestedDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: base) }

        let file = realDir.appendingPathComponent("note.md")
        try "# Note".write(to: file, atomically: true, encoding: .utf8)
        try fm.createSymbolicLink(at: linkDir, withDestinationURL: realDir)

        let messy = linkDir
            .appendingPathComponent("nested")
            .appendingPathComponent("..")
            .appendingPathComponent("note.md")

        let resolved = OpenTarget.canonical(messy)
        let cPath = try #require(realpath(file.path, nil))
        defer { free(cPath) }
        let expected = String(cString: cPath)

        #expect(resolved.path == expected)
        #expect(OpenTarget.canonical(file) == resolved)
    }
}
