import SodaCore
import SwiftUI

struct SodaCommands: Commands {
    @FocusedValue(\.windowModel) private var model
    @AppStorage(AppSettings.autoFollow) private var defaultAutoFollow: Bool = AppSettings.defaultAutoFollow

    var body: some Commands {
        CommandGroup(after: .appInfo) {
            let updater = UpdaterController.shared
            let title = updater.availableUpdateVersion.map { "Check for Updates (\($0))…" } ?? "Check for Updates…"
            Button(title) {
                updater.checkForUpdates()
            }
            .disabled(!updater.canCheckForUpdates)
        }

        CommandGroup(after: .newItem) {
            Button("Open File or Folder…") {
                WindowModel.presentOpenPanel { url in
                    if let model {
                        model.open(url)
                    } else {
                        AppRouter.shared.open([url])
                    }
                }
            }
            .keyboardShortcut("o", modifiers: .command)
        }

        CommandGroup(after: .sidebar) {
            Button("Toggle File Sidebar") {
                model?.toggleSidebar()
            }
            .keyboardShortcut("\\", modifiers: .command)

            Button("Toggle Outline") {
                model?.toggleOutline()
            }
            .keyboardShortcut("o", modifiers: [.command, .shift])

            Button(model?.focus.isOn == true ? "Exit Focus Mode" : "Enter Focus Mode") {
                model?.toggleFocusMode()
            }
            .keyboardShortcut("f", modifiers: [.command, .shift])

            Button(model?.autoFollow.isEffective(defaultEnabled: defaultAutoFollow) == true ? "Disable Auto-Follow" : "Auto-Follow") {
                model?.autoFollow.toggle(defaultEnabled: defaultAutoFollow)
            }
            .keyboardShortcut("f", modifiers: [.option, .command])

            Divider()

            Button("Zoom In") {
                AppSettings.adjustFontScale(delta: 1.0)
            }
            .keyboardShortcut("+", modifiers: .command)

            Button("Zoom Out") {
                AppSettings.adjustFontScale(delta: -1.0)
            }
            .keyboardShortcut("-", modifiers: .command)

            Button("Actual Size") {
                AppSettings.adjustFontScale(delta: 0.0)
            }
            .keyboardShortcut("0", modifiers: .command)

            Divider()

            Menu("Appearance") {
                ForEach(SodaAppearance.allCases) { mode in
                    Button(mode.label) {
                        AppSettings.setAppearance(mode.rawValue)
                    }
                }
            }

            Menu("Theme") {
                ForEach(Array(SodaTheme.allCases.enumerated()), id: \.element.id) { index, theme in
                    Button(theme.label) {
                        AppSettings.setTheme(theme.rawValue)
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")), modifiers: .command)
                }
            }
        }
    }
}
