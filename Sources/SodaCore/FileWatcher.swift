import Foundation
import os

/// Watches a single file on disk and invokes `onChange` whenever its bytes change,
/// including across atomic saves (rename/replace) used by editors and CLI agents.
public final class FileWatcher: @unchecked Sendable {
    private struct FileFingerprint: Equatable {
        let inode: UInt64
        let mtimeSec: Int
        let mtimeNsec: Int
        let size: off_t
    }

    private let url: URL
    private let queue = DispatchQueue(label: "com.soda.filewatcher", qos: .utility)
    private let queueKey = DispatchSpecificKey<UInt8>()
    private let stopped = OSAllocatedUnfairLock(initialState: false)
    private let onChange: @Sendable () -> Void

    private var fileSource: DispatchSourceFileSystemObject?
    private var dirSource: DispatchSourceFileSystemObject?
    private var debounceWorkItem: DispatchWorkItem?
    private var needsFileReattach = false
    private var sawDirectFileEvent = false
    private var lastFingerprint: FileFingerprint?

    public init(url: URL, onChange: @escaping @Sendable () -> Void) {
        self.url = url.standardizedFileURL
        self.onChange = onChange
        queue.setSpecific(key: queueKey, value: 1)
    }

    deinit {
        cancelLocked()
    }

    public func start() {
        queue.async { [weak self] in
            guard let self, !self.isStopped else { return }
            self.lastFingerprint = self.currentFingerprint()
            self.attachFileWatch()
            self.attachDirectoryWatch()
        }
    }

    public func stop() {
        stopped.withLock { $0 = true }
        if DispatchQueue.getSpecific(key: queueKey) != nil {
            cancelLocked()
        } else {
            // Avoid blocking @MainActor behind a .utility queue via queue.sync; the atomic flag suppresses callbacks immediately.
            queue.async {
                self.cancelLocked()
            }
        }
    }

    private var isStopped: Bool {
        stopped.withLock { $0 }
    }

    private func cancelLocked() {
        stopped.withLock { $0 = true }
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        needsFileReattach = false
        sawDirectFileEvent = false
        fileSource?.cancel()
        fileSource = nil
        dirSource?.cancel()
        dirSource = nil
    }

    private func currentFingerprint() -> FileFingerprint? {
        var st = stat()
        guard stat(url.path, &st) == 0 else { return nil }
        return FileFingerprint(
            inode: st.st_ino,
            mtimeSec: st.st_mtimespec.tv_sec,
            mtimeNsec: st.st_mtimespec.tv_nsec,
            size: st.st_size
        )
    }

    private func attachFileWatch() {
        fileSource?.cancel()
        fileSource = nil

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .rename, .delete],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            guard let self, !self.isStopped else { return }
            let flags = source.data
            let replaced = flags.contains(.rename) || flags.contains(.delete)
            self.scheduleNotify(reattachFile: replaced, directFileEvent: true)
        }
        source.setCancelHandler {
            close(fd)
        }
        fileSource = source
        source.resume()
    }

    private func attachDirectoryWatch() {
        dirSource?.cancel()
        dirSource = nil

        let parentPath = url.deletingLastPathComponent().path
        let fd = open(parentPath, O_EVTONLY)
        guard fd >= 0 else { return }

        // Watching the parent catches atomic rename-over-target even if the file FD was missing.
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .rename],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            guard let self, !self.isStopped else { return }
            self.scheduleNotify(reattachFile: self.fileSource == nil, directFileEvent: false)
        }
        source.setCancelHandler {
            close(fd)
        }
        dirSource = source
        source.resume()
    }

    private func scheduleNotify(reattachFile: Bool, directFileEvent: Bool) {
        // Latch across coalesced debounce events so a sibling dir event cannot clear a pending reattach.
        needsFileReattach = needsFileReattach || reattachFile
        sawDirectFileEvent = sawDirectFileEvent || directFileEvent
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isStopped else { return }
            let shouldReattach = self.needsFileReattach
            let wasDirect = self.sawDirectFileEvent
            self.needsFileReattach = false
            self.sawDirectFileEvent = false

            if shouldReattach {
                self.attachFileWatch()
            }

            let latest = self.currentFingerprint()
            let changed = latest != self.lastFingerprint
            self.lastFingerprint = latest
            // Ignore parent-directory churn from unrelated sibling files when the target's stat is unchanged.
            guard wasDirect || shouldReattach || changed else { return }
            guard !self.isStopped else { return }
            self.onChange()
        }
        debounceWorkItem = work
        queue.asyncAfter(deadline: .now() + .milliseconds(60), execute: work)
    }
}
