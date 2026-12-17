import AppKit
import SwiftUI

@MainActor
final class SodaAppDelegate: NSObject, NSApplicationDelegate {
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
        NSApp.activate(ignoringOtherApps: true)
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
