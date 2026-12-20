import Foundation
import Observation

/// Uygulama dili. `system` cihaz dilini izler.
public enum AppLanguage: String, CaseIterable, Codable, Sendable, Identifiable {
    case system
    case english = "en"
    case turkish = "tr"

    public var id: String { rawValue }

    /// SwiftUI ortamına verilecek yerel ayar; `system` için nil.
    public var localeIdentifier: String? {
        self == .system ? nil : rawValue
    }
}

/// Görünüm teması. Uygulama her zaman koyu; `midnight` OLED ekranlar için saf siyah zemin kullanır.
public enum AppTheme: String, CaseIterable, Codable, Sendable, Identifiable {
    case dark
    case midnight

    public var id: String { rawValue }
}

/// Kullanıcı ayarları (UserDefaults'ta saklanır, cihazdan çıkmaz).
@MainActor
@Observable
public final class AppSettings {
    public var soundEnabled: Bool {
        didSet { defaults.set(soundEnabled, forKey: Key.sound) }
    }

    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Key.haptics) }
    }

    public var theme: AppTheme {
        didSet { defaults.set(theme.rawValue, forKey: Key.theme) }
    }

    public var language: AppLanguage {
        didSet { defaults.set(language.rawValue, forKey: Key.language) }
    }

    /// Ana sayfadaki "Devam et" kartı için son oynanan mod (GameID ham değeri).
    public var lastPlayedGame: String? {
        didSet { defaults.set(lastPlayedGame, forKey: Key.lastPlayed) }
    }

    private let defaults: UserDefaults

    private enum Key {
        static let sound = "settings.sound"
        static let haptics = "settings.haptics"
        static let theme = "settings.theme"
        static let language = "settings.language"
        static let lastPlayed = "settings.lastPlayedGame"
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        soundEnabled = defaults.object(forKey: Key.sound) as? Bool ?? true
        hapticsEnabled = defaults.object(forKey: Key.haptics) as? Bool ?? true
        theme = defaults.string(forKey: Key.theme).flatMap(AppTheme.init(rawValue:)) ?? .dark
        language = defaults.string(forKey: Key.language).flatMap(AppLanguage.init(rawValue:)) ?? .system
        lastPlayedGame = defaults.string(forKey: Key.lastPlayed)
    }
}
