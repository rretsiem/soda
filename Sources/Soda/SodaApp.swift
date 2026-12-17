import AppKit
import SodaCore
import SwiftUI

@MainActor
final class SodaAppDelegate: NSObject, NSApplicationDelegate {
    private var defaultsObserver: NSObjectProtocol?

    override init() {
        super.init()
        let urls = CommandLine.arguments.dropFirst()
            .filter { !$0.hasPrefix("-") }
            .map { URL(fileURLWithPath: ($0 as NSString).expandingTildeInPath) }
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
        _ = UpdaterController.shared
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
