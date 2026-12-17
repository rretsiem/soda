import AppKit
import SwiftUI

@MainActor
final class SodaAppDelegate: NSObject, NSApplicationDelegate {
    private var pendingCLIURL: URL?

    override init() {
        super.init()
        let args = Array(CommandLine.arguments.dropFirst())
        if let path = args.first(where: { !$0.hasPrefix("-") }) {
            let expanded = (path as NSString).expandingTildeInPath
            pendingCLIURL = URL(fileURLWithPath: expanded).standardizedFileURL
        }
    }

    func consumeInitialURL() -> URL? {
        defer { pendingCLIURL = nil }
        return pendingCLIURL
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
        WindowGroup {
            ContentView(initialURL: appDelegate.consumeInitialURL())
                .frame(minWidth: 520, minHeight: 420)
        }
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
