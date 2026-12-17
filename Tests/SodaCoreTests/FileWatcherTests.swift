import Foundation
import os
import SodaCore
import Testing

@Suite("FileWatcher")
struct FileWatcherTests {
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
