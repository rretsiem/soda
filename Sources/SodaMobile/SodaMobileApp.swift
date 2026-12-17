import Observation
import SodaCore
import SwiftUI

@MainActor
@Observable
final class MobileAppRouter {
    static let shared = MobileAppRouter()

    var pendingURL: URL?

    private init() {}

    func open(_ url: URL) {
        pendingURL = url
    }

    func consumePending() -> URL? {
        defer { pendingURL = nil }
        return pendingURL
    }
}

@main
struct SodaMobileApp: App {
    @AppStorage(AppSettings.appearance) private var appearanceRaw: String = AppSettings.defaultAppearance.rawValue

    private var preferredScheme: ColorScheme? {
        switch SodaAppearance(rawValue: appearanceRaw) ?? AppSettings.defaultAppearance {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var body: some Scene {
        WindowGroup {
            MobileRootView()
                .preferredColorScheme(preferredScheme)
                .onOpenURL { url in
                    MobileAppRouter.shared.open(url)
                }
        }
    }
}
