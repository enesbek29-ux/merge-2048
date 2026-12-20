import Foundation
import MergeCore
import Preferences

#if canImport(UIKit)
import UIKit
#endif

/// Oyun olaylarına ses ve titreşimle karşılık verir.
///
/// Ayarlardan ses veya titreşim kapatılırsa ilgili çıktı tamamen susar. Ses, cihazın
/// sessiz anahtarına uyar ve arka planda çalan müziği kesmez (`.ambient`).
@MainActor
public final class FeedbackCenter: GameEventObserver {
    private let settings: AppSettings
    private let sound: SoundEngine
    #if canImport(UIKit)
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notification = UINotificationFeedbackGenerator()
    #endif
    /// Aynı anda çok sayıda olay gelirse (Drop zinciri) çıktıyı seyreltir.
    private var lastOutput = Date.distantPast
    private let minimumInterval: TimeInterval = 0.045

    public init(settings: AppSettings) {
        self.settings = settings
        self.sound = SoundEngine()
    }

    public func gameEvents(_ events: [GameEvent], in game: GameID) {
        guard let cue = Self.cue(for: events) else { return }
        let now = Date()
        if cue.priority < 2 && now.timeIntervalSince(lastOutput) < minimumInterval { return }
        lastOutput = now
        if settings.soundEnabled { sound.play(cue.sound) }
        if settings.hapticsEnabled { haptic(cue.haptic) }
    }

    // MARK: - Olay → geri bildirim

    struct Cue: Equatable {
        var sound: SoundEngine.Sound
        var haptic: Haptic
        /// 2: kazanma / kaybetme (seyreltilmez), 1: zincir, 0: sıradan.
        var priority: Int
    }

    enum Haptic: Equatable {
        case light, medium, strong, success, failure
    }

    /// En önemli olaya göre tek bir geri bildirim seçer.
    static func cue(for events: [GameEvent]) -> Cue? {
        if events.contains(.won) { return Cue(sound: .win, haptic: .success, priority: 2) }
        if events.contains(.gameOver) { return Cue(sound: .gameOver, haptic: .failure, priority: 2) }
        var highest = 0
        var chain = 0
        var moved = false
        for event in events {
            switch event {
            case .merged(let value, _): highest = max(highest, value)
            case .chain(let length): chain = max(chain, length)
            case .moved: moved = true
            default: break
            }
        }
        if highest > 0 {
            let level = max(1, highest.trailingZeroBitCount)
            if chain >= 3 { return Cue(sound: .merge(level: level), haptic: .strong, priority: 1) }
            return Cue(sound: .merge(level: level), haptic: level >= 7 ? .medium : .light, priority: 0)
        }
        if moved { return Cue(sound: .move, haptic: .light, priority: 0) }
        return nil
    }

    private func haptic(_ kind: Haptic) {
        #if canImport(UIKit)
        switch kind {
        case .light: light.impactOccurred(intensity: 0.6)
        case .medium: medium.impactOccurred()
        case .strong: rigid.impactOccurred()
        case .success: notification.notificationOccurred(.success)
        case .failure: notification.notificationOccurred(.error)
        }
        #endif
    }
}
