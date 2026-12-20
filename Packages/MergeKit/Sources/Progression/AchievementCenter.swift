import Foundation
import MergeCore
import Observation

/// Başarımları izler, kaydeder ve yeni açılanları bildirim kuyruğuna koyar.
@MainActor
@Observable
public final class AchievementCenter: GameEventObserver {
    /// Açılan başarımlar ve açıldıkları an.
    public private(set) var unlocked: [AchievementID: Date]
    /// Ekranda gösterilecek "başarım açıldı" bildirimi.
    public private(set) var banner: AchievementID?

    private var queue: [AchievementID] = []
    private let file: JSONFile<[AchievementID: Date]>
    private let now: () -> Date

    public init(directory: URL = ProgressionStorage.defaultDirectory(), now: @escaping () -> Date = Date.init) {
        file = JSONFile(url: directory.appendingPathComponent("achievements.json"))
        self.now = now
        unlocked = file.load() ?? [:]
    }

    public var unlockedCount: Int { unlocked.count }
    public var totalCount: Int { AchievementID.allCases.count }

    public func isUnlocked(_ id: AchievementID) -> Bool {
        unlocked[id] != nil
    }

    // MARK: - GameEventObserver

    public func gameEvents(_ events: [GameEvent], in game: GameID) {
        unlock(AchievementRules.unlocked(by: events, in: game, excluding: Set(unlocked.keys)))
    }

    public func gameFinished(_ summary: GameSummary) {
        unlock(AchievementRules.unlocked(by: summary, excluding: Set(unlocked.keys)))
    }

    // MARK: - Bildirim

    /// Gösterilen bildirimi kapatır; kuyrukta başka varsa sıradakine geçer.
    public func dismissBanner() {
        banner = queue.isEmpty ? nil : queue.removeFirst()
    }

    /// Tüm başarımları sıfırlar (Ayarlar).
    public func reset() {
        unlocked = [:]
        queue = []
        banner = nil
        file.delete()
    }

    private func unlock(_ ids: [AchievementID]) {
        guard !ids.isEmpty else { return }
        let date = now()
        for id in ids where unlocked[id] == nil {
            unlocked[id] = date
            if banner == nil {
                banner = id
            } else {
                queue.append(id)
            }
        }
        file.save(unlocked)
    }
}
