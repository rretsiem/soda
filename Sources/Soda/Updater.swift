import Combine
import Foundation
import Observation
import Sparkle

/// Wraps Sparkle 2 using gentle scheduled reminders so background checks never pop
/// a modal dialog over the user's work. Instead, `availableUpdateVersion` drives a
/// subtle link in the status bar; clicking it (or choosing Check for Updates…) opens
/// Sparkle's standard update sheet.
@MainActor
@Observable
final class UpdaterController: NSObject {
    static let shared = UpdaterController()

    private(set) var canCheckForUpdates = false
    private(set) var availableUpdateVersion: String?

    private var controller: SPUStandardUpdaterController?
    private var cancellable: AnyCancellable?
    private var didAttemptStart = false

    private override init() {
        super.init()
    }

    /// Initializes Sparkle once, after launch so signature/XPC setup does not block the first window.
    func startIfNeeded() {
        guard !didAttemptStart else { return }
        didAttemptStart = true

        // Skip starting Sparkle in local dev builds that do not yet embed a public EdDSA key.
        let key = (Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        guard !key.isEmpty else { return }

        let updaterController = SPUStandardUpdaterController(
            startingUpdater: true,
            updaterDelegate: nil,
            userDriverDelegate: self
        )
        controller = updaterController
        cancellable = updaterController.updater
            .publisher(for: \.canCheckForUpdates, options: [.initial, .new])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] value in
                self?.canCheckForUpdates = value
            }
    }

    func checkForUpdates() {
        startIfNeeded()
        controller?.checkForUpdates(nil)
    }
}

extension UpdaterController: SPUStandardUserDriverDelegate {
    nonisolated var supportsGentleScheduledUpdateReminders: Bool { true }

    nonisolated func standardUserDriverShouldHandleShowingScheduledUpdate(
        _ update: SUAppcastItem,
        andInImmediateFocus immediateFocus: Bool
    ) -> Bool {
        false
    }

    nonisolated func standardUserDriverWillHandleShowingUpdate(
        _ handleShowingUpdate: Bool,
        forUpdate update: SUAppcastItem,
        state: SPUUserUpdateState
    ) {
        let version = handleShowingUpdate ? nil : update.displayVersionString
        Task { @MainActor in
            self.availableUpdateVersion = version
        }
    }

    nonisolated func standardUserDriverDidReceiveUserAttention(forUpdate update: SUAppcastItem) {
        Task { @MainActor in
            self.availableUpdateVersion = nil
        }
    }

    nonisolated func standardUserDriverWillFinishUpdateSession() {
        Task { @MainActor in
            self.availableUpdateVersion = nil
        }
    }
}
