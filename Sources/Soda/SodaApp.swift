import AppKit
import SwiftUI

extension Notification.Name {
    static let sodaOpenFile = Notification.Name("soda.openFile")
    static let sodaOpenExternalURL = Notification.Name("soda.openExternalURL")
    static let sodaToggleSidebar = Notification.Name("soda.toggleSidebar")
    static let sodaToggleOutline = Notification.Name("soda.toggleOutline")
    static let sodaToggleFind = Notification.Name("soda.toggleFind")
    static let sodaZoom = Notification.Name("soda.zoom")
    static let sodaSelectTheme = Notification.Name("soda.selectTheme")
    static let sodaSelectAppearance = Notification.Name("soda.selectAppearance")
    static let sodaJumpToHeading = Notification.Name("soda.jumpToHeading")
}

@MainActor
final class SodaAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = true
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard let first = urls.first else { return }
        NotificationCenter.default.post(name: .sodaOpenExternalURL, object: first)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

@main
struct SodaApp: App {
    @NSApplicationDelegateAdaptor(SodaAppDelegate.self) private var appDelegate

    private var cliInitialURL: URL? {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let path = args.first(where: { !$0.hasPrefix("-") }) else { return nil }
        let expanded = (path as NSString).expandingTildeInPath
        return URL(fileURLWithPath: expanded).standardizedFileURL
    }

    var body: some Scene {
        WindowGroup {
            ContentView(initialURL: cliInitialURL)
                .frame(minWidth: 520, minHeight: 420)
        }
        .windowStyle(.titleBar)
        .windowToolbarStyle(.unifiedCompact(showsTitle: true))
        .defaultSize(width: 860, height: 700)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open File or Folder…") {
                    NotificationCenter.default.post(name: .sodaOpenFile, object: nil)
                }
                .keyboardShortcut("o", modifiers: .command)
            }

            CommandGroup(after: .textEditing) {
                Button("Find…") {
                    NotificationCenter.default.post(name: .sodaToggleFind, object: nil)
                }
                .keyboardShortcut("f", modifiers: .command)
            }

            CommandGroup(after: .sidebar) {
                Button("Toggle File Sidebar") {
                    NotificationCenter.default.post(name: .sodaToggleSidebar, object: nil)
                }
                .keyboardShortcut("\\", modifiers: .command)

                Button("Toggle Outline") {
                    NotificationCenter.default.post(name: .sodaToggleOutline, object: nil)
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])

                Divider()

                Button("Zoom In") {
                    NotificationCenter.default.post(name: .sodaZoom, object: 1.0)
                }
                .keyboardShortcut("+", modifiers: .command)

                Button("Zoom Out") {
                    NotificationCenter.default.post(name: .sodaZoom, object: -1.0)
                }
                .keyboardShortcut("-", modifiers: .command)

                Button("Actual Size") {
                    NotificationCenter.default.post(name: .sodaZoom, object: 0.0)
                }
                .keyboardShortcut("0", modifiers: .command)

                Divider()

                Menu("Appearance") {
                    ForEach(SodaAppearance.allCases) { mode in
                        Button(mode.label) {
                            NotificationCenter.default.post(name: .sodaSelectAppearance, object: mode)
                        }
                    }
                }

                Menu("Theme") {
                    ForEach(Array(SodaTheme.allCases.enumerated()), id: \.element.id) { index, theme in
                        Button(theme.label) {
                            NotificationCenter.default.post(name: .sodaSelectTheme, object: theme)
                        }
                        .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                    }
                }
            }
        }

        Settings {
            SettingsView()
        }
    }
}
