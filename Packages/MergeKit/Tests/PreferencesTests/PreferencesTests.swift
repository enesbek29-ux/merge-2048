import Foundation
@testable import Preferences
import Testing

@Suite("Ayarlar")
@MainActor
struct AppSettingsTests {
    private func defaults() -> UserDefaults {
        let name = "PreferencesTests-\(UUID().uuidString)"
        return UserDefaults(suiteName: name)!
    }

    @Test("Varsayılanlar: ses ve titreşim açık, sıcak tema, sistem dili")
    func defaultsValues() {
        let settings = AppSettings(defaults: defaults())
        #expect(settings.soundEnabled)
        #expect(settings.hapticsEnabled)
        #expect(settings.theme == .warm)
        #expect(!AppTheme.warm.isDark && AppTheme.midnight.isDark)
        #expect(settings.language == .system)
        #expect(settings.lastPlayedGame == nil)
    }

    @Test("Değişiklikler kalıcıdır")
    func persists() {
        let store = defaults()
        let settings = AppSettings(defaults: store)
        settings.soundEnabled = false
        settings.hapticsEnabled = false
        settings.theme = .midnight
        settings.language = .turkish
        settings.lastPlayedGame = "drop"

        let reloaded = AppSettings(defaults: store)
        #expect(!reloaded.soundEnabled)
        #expect(!reloaded.hapticsEnabled)
        #expect(reloaded.theme == .midnight)
        #expect(reloaded.language == .turkish)
        #expect(reloaded.lastPlayedGame == "drop")
        #expect(AppLanguage.system.localeIdentifier == nil)
        #expect(AppLanguage.turkish.localeIdentifier == "tr")
    }
}
