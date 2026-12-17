import Foundation
import os
@testable import SodaCore
import Testing

@Suite("FileWriteQueue")
struct FileWriteQueueTests {
    @Test("Concurrent writes to the same file never overlap and drop no updates")
    func serializesWritesPerFileWithoutDrops() async throws {
        struct State {
            var active = 0
            var maxActive = 0
            var written: [String] = []
        }

        let state = OSAllocatedUnfairLock(initialState: State())
        let queue = FileWriteQueue { contents, _ in
            state.withLock { s in
                s.active += 1
                s.maxActive = max(s.maxActive, s.active)
            }
            // Brief pause so unsynchronized writes would reliably overlap.
            Thread.sleep(forTimeInterval: 0.005)
            state.withLock { s in
                s.written.append(contents)
                s.active -= 1
            }
        }

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("soda-writeq-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appendingPathComponent("doc.md")
        let alias = dir.appendingPathComponent("./doc.md")
        try "".write(to: file, atomically: true, encoding: .utf8)

        let expected = (0..<12).map { "v\($0)" }
        try await withThrowingTaskGroup(of: Void.self) { group in
            for (index, payload) in expected.enumerated() {
                let target = index.isMultiple(of: 2) ? file : alias
                group.addTask {
                    try await queue.write(payload, to: target)
                }
            }
            try await group.waitForAll()
        }

        let snapshot = state.withLock { $0 }
        #expect(snapshot.maxActive == 1)
        #expect(Set(snapshot.written) == Set(expected))
        #expect(snapshot.written.count == expected.count)
    }

    @Test("A failing write does not block subsequent writes to the same file")
    func failingWriteDoesNotStallQueue() async throws {
        struct Boom: Error {}
        let queue = FileWriteQueue { contents, url in
            if contents == "fail" {
                throw Boom()
            }
            try contents.write(to: url, atomically: true, encoding: .utf8)
        }

        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("soda-writeq-err-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appendingPathComponent("doc.md")
        try "initial".write(to: file, atomically: true, encoding: .utf8)

        await #expect(throws: Boom.self) {
            try await queue.write("fail", to: file)
        }
        try await queue.write("recovered", to: file)

        let disk = try String(contentsOf: file, encoding: .utf8)
        #expect(disk == "recovered")
    }

    @Test("Sequential writes land atomically on disk with final payload intact")
    func sequentialWritesPersistFinalContent() async throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("soda-writeq-disk-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let file = dir.appendingPathComponent("notes.md")
        let queue = FileWriteQueue()
        let payloads = (1...20).map { "- [x] item \($0)\n" }

        for payload in payloads {
            try await queue.write(payload, to: file)
        }

        let disk = try String(contentsOf: file, encoding: .utf8)
        #expect(disk == "- [x] item 20\n")
    }
}
