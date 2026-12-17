import Foundation
import SodaCore
import Testing

@Suite("AppSettings")
struct AppSettingsTests {
    private func makeDefaults() throws -> (defaults: UserDefaults, suite: String) {
        let suite = "soda.tests.appsettings.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        return (defaults, suite)
    }

    @Test("setTheme accepts valid themes and rejects unknown values")
    func setThemeValidAndInvalid() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(AppSettings.setTheme("nope", in: defaults) == false)
        #expect(defaults.object(forKey: "soda.theme") == nil)

        for raw in ["default", "paper", "sepia", "nord", "solarized", "gruvbox"] {
            #expect(AppSettings.setTheme(raw, in: defaults) == true)
            let reopened = try #require(UserDefaults(suiteName: suite))
            #expect(reopened.string(forKey: "soda.theme") == raw)
        }

        #expect(AppSettings.setTheme("nope", in: defaults) == false)
        #expect(defaults.string(forKey: "soda.theme") == "gruvbox")
    }

    @Test("setAppearance accepts valid appearances and rejects unknown values")
    func setAppearanceValidAndInvalid() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(AppSettings.setAppearance("nope", in: defaults) == false)
        #expect(defaults.object(forKey: "soda.appearance") == nil)

        for raw in ["system", "light", "dark"] {
            #expect(AppSettings.setAppearance(raw, in: defaults) == true)
            let reopened = try #require(UserDefaults(suiteName: suite))
            #expect(reopened.string(forKey: "soda.appearance") == raw)
        }

        #expect(AppSettings.setAppearance("nope", in: defaults) == false)
        #expect(defaults.string(forKey: "soda.appearance") == "dark")
    }

    @Test("toggleAutoFollow flips false to true to false")
    func toggleAutoFollowFlips() throws {
        let (defaults, suite) = try makeDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        #expect(defaults.bool(forKey: "soda.autoFollow") == false)
        #expect(AppSettings.toggleAutoFollow(in: defaults) == true)
        #expect(try #require(UserDefaults(suiteName: suite)).bool(forKey: "soda.autoFollow") == true)
        #expect(AppSettings.toggleAutoFollow(in: defaults) == false)
        #expect(try #require(UserDefaults(suiteName: suite)).bool(forKey: "soda.autoFollow") == false)
    }
}
