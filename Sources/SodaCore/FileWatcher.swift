import Foundation

/// Watches a single file on disk and invokes `onChange` whenever its bytes change,
/// including across atomic saves (rename/replace) used by editors and CLI agents.
public final class FileWatcher: @unchecked Sendable {
    private let url: URL
    private let queue = DispatchQueue(label: "com.soda.filewatcher", qos: .utility)
    private let queueKey = DispatchSpecificKey<UInt8>()
    private let onChange: @Sendable () -> Void

    private var fileSource: DispatchSourceFileSystemObject?
    private var dirSource: DispatchSourceFileSystemObject?
    private var debounceWorkItem: DispatchWorkItem?
    private var isStopped = false

    public init(url: URL, onChange: @escaping @Sendable () -> Void) {
        self.url = url.standardizedFileURL
        self.onChange = onChange
        queue.setSpecific(key: queueKey, value: 1)
    }

    deinit {
        // No other strong reference exists during deinit; avoid queue.sync deadlock.
        cancelLocked()
    }

    public func start() {
        queue.async { [weak self] in
            guard let self, !self.isStopped else { return }
            self.attachFileWatch()
            self.attachDirectoryWatch()
        }
    }

    public func stop() {
        if DispatchQueue.getSpecific(key: queueKey) != nil {
            cancelLocked()
        } else {
            queue.sync {
                cancelLocked()
            }
        }
    }

    private func cancelLocked() {
        isStopped = true
        debounceWorkItem?.cancel()
        debounceWorkItem = nil
        fileSource?.cancel()
        fileSource = nil
        dirSource?.cancel()
        dirSource = nil
    }

    private func attachFileWatch() {
        fileSource?.cancel()
        fileSource = nil

        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }

        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .attrib, .rename, .delete],
            queue: queue
        )
        source.setEventHandler { [weak self] in
            guard let self, !self.isStopped else { return }
            let flags = source.data
            if flags.contains(.rename) || flags.contains(.delete) {
                // Atomic save replaced the inode; re-attach after the rename settles.
                self.scheduleNotify(reattachFile: true)
            } else {
                self.scheduleNotify(reattachFile: false)
            }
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
            self.scheduleNotify(reattachFile: self.fileSource == nil)
        }
        source.setCancelHandler {
            close(fd)
        }
        dirSource = source
        source.resume()
    }

    private func scheduleNotify(reattachFile: Bool) {
        debounceWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, !self.isStopped else { return }
            if reattachFile {
                self.attachFileWatch()
            }
            self.onChange()
        }
        debounceWorkItem = work
        queue.asyncAfter(deadline: .now() + .milliseconds(60), execute: work)
    }
}
