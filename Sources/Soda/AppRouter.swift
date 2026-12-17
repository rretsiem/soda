import Foundation
import SodaCore
import SwiftUI

@MainActor
final class AppRouter {
    static let shared = AppRouter()

    private var pending: [URL] = []
    private var openWindow: OpenWindowAction?
    private(set) var hasHandledInitialWindow = false

    private init() {}

    func open(_ urls: [URL]) {
        var seen = Set<URL>()
        let unique = urls
            .map(OpenTarget.canonical)
            .filter { seen.insert($0).inserted }

        guard !unique.isEmpty else { return }

        if let openWindow, hasHandledInitialWindow {
            for url in unique {
                openWindow(value: url)
            }
            return
        }

        for url in unique where !pending.contains(url) {
            pending.append(url)
        }
        flushIfReady()
    }

    func register(openWindow: OpenWindowAction) {
        self.openWindow = openWindow
        hasHandledInitialWindow = true
        flushIfReady()
    }

    func consumePendingForInitialWindow() -> URL? {
        guard !hasHandledInitialWindow else { return nil }
        hasHandledInitialWindow = true
        guard !pending.isEmpty else { return nil }
        let first = pending.removeFirst()
        flushIfReady()
        return first
    }

    private func flushIfReady() {
        guard hasHandledInitialWindow, let openWindow, !pending.isEmpty else { return }
        let remaining = pending
        pending.removeAll()
        for url in remaining {
            openWindow(value: url)
        }
    }
}
