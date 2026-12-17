import Foundation

/// Serializes atomic UTF-8 file writes per canonical URL off the caller's actor.
public actor FileWriteQueue {
    public static let shared = FileWriteQueue()

    public typealias Writer = @Sendable (String, URL) throws -> Void

    private let writer: Writer
    private var pending: [URL: Task<Void, Never>] = [:]

    public init() {
        self.writer = { contents, url in
            try contents.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    init(writer: @escaping Writer) {
        self.writer = writer
    }

    /// Writes `contents` to `url` after any earlier write targeting the same canonical file completes.
    public func write(_ contents: String, to url: URL) async throws {
        let key = OpenTarget.canonical(url)
        let previous = pending[key]
        let writer = self.writer

        let task = Task.detached(priority: .userInitiated) {
            await previous?.value
            try Task.checkCancellation()
            try writer(contents, url)
        }
        let tail = Task<Void, Never> {
            _ = try? await task.value
        }
        pending[key] = tail
        defer {
            if pending[key] == tail {
                pending.removeValue(forKey: key)
            }
        }
        try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }
}
