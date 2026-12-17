import AppKit
import SodaCore
import SwiftUI

@MainActor
final class SodaAppDelegate: NSObject, NSApplicationDelegate {
    private var defaultsObserver: NSObjectProtocol?

    override init() {
        super.init()
        var urls: [URL] = []
        var skipFlagValue = false
        for arg in CommandLine.arguments.dropFirst() {
            if arg.hasPrefix("-psn_") {
                skipFlagValue = false
                continue
            }
            if arg.hasPrefix("-") {
                skipFlagValue = true
                continue
            }
            let expanded = (arg as NSString).expandingTildeInPath
            if skipFlagValue {
                skipFlagValue = false
                // Skip LaunchServices/UserDefaults flag values (e.g. -NSDocumentRevisionsDebugMode YES).
                if !FileManager.default.fileExists(atPath: expanded) {
                    continue
                }
            }
            urls.append(URL(fileURLWithPath: expanded))
        }
        if !urls.isEmpty {
            AppRouter.shared.open(urls)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        AppRouter.shared.open(urls)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = true
        NSApp.setActivationPolicy(.regular)
        applyAppearance()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: UserDefaults.standard,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.applyAppearance()
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        Task { @MainActor in
            await Task.yield()
            UpdaterController.shared.startIfNeeded()
        }
    }

    /// Drive appearance through NSApp so returning to `.system` resets to the real OS appearance
    /// (SwiftUI's `.preferredColorScheme(nil)` leaves the prior `.dark` NSAppearance stuck on macOS).
    private func applyAppearance() {
        let raw = UserDefaults.standard.string(forKey: AppSettings.appearance)
        let mode = raw.flatMap(SodaAppearance.init(rawValue:)) ?? AppSettings.defaultAppearance
        let target: NSAppearance? = switch mode {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        if NSApp.appearance?.name != target?.name {
            NSApp.appearance = target
        }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct SodaApp: App {
    @NSApplicationDelegateAdaptor(SodaAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup(for: URL.self) { $target in
            ContentView(target: $target)
                .frame(minWidth: 520, minHeight: 420)
        }
        .restorationBehavior(.disabled)
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unifiedCompact(showsTitle: true))
        .defaultSize(width: 860, height: 700)
        .commands {
            SodaCommands()
            FindCommands()
            ReviewCommands()
        }

        Settings {
            SettingsView()
        }
    }
}
