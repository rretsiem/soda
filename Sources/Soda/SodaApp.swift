import AppKit
import SwiftUI

struct SodaWindowActions: Sendable {
    let openFile: @MainActor () -> Void
    let toggleSidebar: @MainActor () -> Void
    let toggleOutline: @MainActor () -> Void
    let toggleFind: @MainActor () -> Void
}

private struct SodaWindowActionsKey: FocusedValueKey {
    typealias Value = SodaWindowActions
}

extension FocusedValues {
    var windowActions: SodaWindowActions? {
        get { self[SodaWindowActionsKey.self] }
        set { self[SodaWindowActionsKey.self] = newValue }
    }
}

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
        }

        Settings {
            SettingsView()
        }
    }
}

private struct SodaCommands: Commands {
    @FocusedValue(\.windowActions) private var actions

    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("Open File or Folder…") {
                actions?.openFile()
            }
            .keyboardShortcut("o", modifiers: .command)
        }

        CommandGroup(after: .textEditing) {
            Button("Find…") {
                actions?.toggleFind()
            }
            .keyboardShortcut("f", modifiers: .command)
        }

        CommandGroup(after: .sidebar) {
            Button("Toggle File Sidebar") {
                actions?.toggleSidebar()
            }
            .keyboardShortcut("\\", modifiers: .command)

            Button("Toggle Outline") {
                actions?.toggleOutline()
            }
            .keyboardShortcut("o", modifiers: [.command, .shift])

            Divider()

            Button("Zoom In") {
                adjustZoom(delta: 1.0)
            }
            .keyboardShortcut("+", modifiers: .command)

            Button("Zoom Out") {
                adjustZoom(delta: -1.0)
            }
            .keyboardShortcut("-", modifiers: .command)

            Button("Actual Size") {
                adjustZoom(delta: 0.0)
            }
            .keyboardShortcut("0", modifiers: .command)

            Divider()

            Menu("Appearance") {
                ForEach(SodaAppearance.allCases) { mode in
                    Button(mode.label) {
                        UserDefaults.standard.set(mode.rawValue, forKey: "soda.appearance")
                    }
                }
            }

            Menu("Theme") {
                ForEach(Array(SodaTheme.allCases.enumerated()), id: \.element.id) { index, theme in
                    Button(theme.label) {
                        UserDefaults.standard.set(theme.rawValue, forKey: "soda.theme")
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
            }
        }
    }

    private func adjustZoom(delta: Double) {
        if delta == 0 {
            UserDefaults.standard.set(1.0, forKey: "soda.fontScale")
            return
        }
        let current = UserDefaults.standard.object(forKey: "soda.fontScale") as? Double ?? 1.0
        let updated = min(1.8, max(0.7, ((current + delta * 0.1) * 100).rounded() / 100))
        UserDefaults.standard.set(updated, forKey: "soda.fontScale")
    }
}
