import AppIntents
import Foundation
import SodaCore
import UniformTypeIdentifiers

private extension UTType {
    static let markdown = UTType(importedAs: "net.daringfireball.markdown")
}

enum SodaIntentError: LocalizedError, CustomLocalizedStringResourceConvertible {
    case missingFileURL

    var localizedStringResource: LocalizedStringResource {
        switch self {
        case .missingFileURL:
            "This file is not stored on disk and cannot be opened in Soda."
        }
    }

    var errorDescription: String? {
        String(localized: localizedStringResource)
    }
}

enum SodaThemeOption: String, AppEnum {
    case `default`
    case paper
    case sepia
    case nord
    case solarized
    case gruvbox

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Theme"
    static let caseDisplayRepresentations: [SodaThemeOption: DisplayRepresentation] = [
        .default: "Default",
        .paper: "Paper",
        .sepia: "Sepia",
        .nord: "Nord",
        .solarized: "Solarized",
        .gruvbox: "Gruvbox"
    ]
}

enum SodaAppearanceOption: String, AppEnum {
    case system
    case light
    case dark

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Appearance"
    static let caseDisplayRepresentations: [SodaAppearanceOption: DisplayRepresentation] = [
        .system: "System",
        .light: "Light",
        .dark: "Dark"
    ]
}

struct OpenInSodaIntent: AppIntent {
    static let title: LocalizedStringResource = "Open in Soda"
    static let supportedModes: IntentModes = .foreground

    @Parameter(title: "File", supportedContentTypes: [.markdown, .plainText, .folder])
    var file: IntentFile

    func perform() async throws -> some IntentResult {
        guard let fileURL = file.fileURL else { throw SodaIntentError.missingFileURL }
        await AppRouter.shared.open([fileURL])
        return .result()
    }
}

struct SwitchThemeIntent: AppIntent {
    static let title: LocalizedStringResource = "Switch Soda Theme"

    @Parameter(title: "Theme")
    var theme: SodaThemeOption

    func perform() async throws -> some IntentResult {
        AppSettings.setTheme(theme.rawValue, in: .standard)
        return .result()
    }
}

struct SwitchAppearanceIntent: AppIntent {
    static let title: LocalizedStringResource = "Switch Soda Appearance"

    @Parameter(title: "Appearance")
    var appearance: SodaAppearanceOption

    func perform() async throws -> some IntentResult {
        AppSettings.setAppearance(appearance.rawValue, in: .standard)
        return .result()
    }
}

struct ToggleAutoFollowIntent: AppIntent {
    static let title: LocalizedStringResource = "Toggle Auto-Follow"

    func perform() async throws -> some IntentResult {
        AppSettings.toggleAutoFollow(in: .standard)
        return .result()
    }
}

struct SodaShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenInSodaIntent(),
            phrases: ["Open a file in \(.applicationName)"],
            shortTitle: "Open File",
            systemImageName: "doc.text"
        )
        AppShortcut(
            intent: SwitchThemeIntent(),
            phrases: ["Switch \(.applicationName) theme"],
            shortTitle: "Switch Theme",
            systemImageName: "paintpalette"
        )
        AppShortcut(
            intent: SwitchAppearanceIntent(),
            phrases: ["Switch \(.applicationName) appearance"],
            shortTitle: "Switch Appearance",
            systemImageName: "circle.lefthalf.filled"
        )
        AppShortcut(
            intent: ToggleAutoFollowIntent(),
            phrases: ["Toggle auto-follow in \(.applicationName)"],
            shortTitle: "Toggle Auto-Follow",
            systemImageName: "arrow.down.to.line"
        )
    }
}
