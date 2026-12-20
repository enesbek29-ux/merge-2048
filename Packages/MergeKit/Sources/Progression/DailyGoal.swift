import Foundation
import MergeCore
import Observation

/// Bir günün ilerlemesi.
public struct DayProgress: Codable, Equatable, Sendable {
    public var score: Int = 0
    public var games: Int = 0
    public var merges: Int = 0

    public init(score: Int = 0, games: Int = 0, merges: Int = 0) {
        self.score = score
        self.games = games
        self.merges = merges
    }
}

/// Günlük hedef: tüm modlarda gün içinde toplanan puan. Hedefe ulaşılan art arda
/// günler "seri" olarak sayılır.
@MainActor
@Observable
public final class DailyGoalTracker: GameEventObserver {
    public static let defaultTarget = 5_000
    /// Saklanan en eski gün (eski kayıtlar budanır).
    static let retainedDays = 60

    public private(set) var days: [String: DayProgress]
    public let target: Int

    private let file: JSONFile<[String: DayProgress]>
    private let calendar: Calendar
    private let now: () -> Date

    public init(
        directory: URL = ProgressionStorage.defaultDirectory(),
        target: Int = DailyGoalTracker.defaultTarget,
        calendar: Calendar = .current,
        now: @escaping () -> Date = Date.init
    ) {
        file = JSONFile(url: directory.appendingPathComponent("daily.json"))
        self.target = target
        self.calendar = calendar
        self.now = now
        days = file.load() ?? [:]
    }

    // MARK: - Bugün

    public var today: DayProgress { days[key(for: now())] ?? DayProgress() }

    /// 0…1
    public var todayFraction: Double {
        min(1, Double(today.score) / Double(max(1, target)))
    }

    public var isTodayComplete: Bool { today.score >= target }

    /// Hedefe ulaşılan art arda gün sayısı. Bugün henüz tamamlanmadıysa dünden geriye sayılır.
    public var streak: Int {
        var date = now()
        if !isTodayComplete {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: date) else { return 0 }
            date = yesterday
        }
        var count = 0
        while (days[key(for: date)]?.score ?? 0) >= target {
            count += 1
            guard let previous = calendar.date(byAdding: .day, value: -1, to: date) else { break }
            date = previous
        }
        return count
    }

    /// Son `count` günün puanları, eskiden yeniye (grafik için).
    public func recentDays(_ count: Int) -> [(date: Date, progress: DayProgress)] {
        let start = calendar.startOfDay(for: now())
        return (0..<count).reversed().compactMap { offset in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: start) else { return nil }
            return (date, days[key(for: date)] ?? DayProgress())
        }
    }

    // MARK: - GameEventObserver

    public func gameEvents(_ events: [GameEvent], in game: GameID) {
        var gained = 0
        var merges = 0
        for event in events {
            switch event {
            case .scoreChanged(_, let delta): gained += max(0, delta)
            case .merged: merges += 1
            default: break
            }
        }
        guard gained > 0 || merges > 0 else { return }
        update { $0.score += gained; $0.merges += merges }
    }

    public func gameFinished(_ summary: GameSummary) {
        update { $0.games += 1 }
    }

    public func reset() {
        days = [:]
        file.delete()
    }

    // MARK: - İç işler

    private func update(_ change: (inout DayProgress) -> Void) {
        let todayKey = key(for: now())
        var progress = days[todayKey] ?? DayProgress()
        change(&progress)
        days[todayKey] = progress
        prune()
        file.save(days)
    }

    private func prune() {
        guard days.count > Self.retainedDays,
              let cutoff = calendar.date(byAdding: .day, value: -Self.retainedDays, to: now()) else { return }
        let cutoffKey = key(for: cutoff)
        days = days.filter { $0.key >= cutoffKey }
    }

    func key(for date: Date) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }
}
