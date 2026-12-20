import Foundation
import MergeCore
@testable import Progression
import Testing

private func tempDir() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent("Progress-\(UUID().uuidString)", isDirectory: true)
}

private func summary(_ game: GameID, highest: Int, merges: Int = 5, chain: Int = 0, won: Bool = false, score: Int = 100) -> GameSummary {
    GameSummary(
        gameID: game, startedAt: Date(timeIntervalSince1970: 0), endedAt: Date(timeIntervalSince1970: 60),
        score: score, highestTile: highest, mergeCount: merges, moveCount: 10, longestChain: chain, won: won
    )
}

@Suite("Başarım kuralları")
struct AchievementRuleTests {
    @Test("İlk birleşme her modda açılır")
    func firstMerge() {
        for game in GameID.allCases {
            #expect(AchievementRules.unlocked(by: [.merged(value: 4, count: 2)], in: game) == [.firstMerge])
        }
        #expect(AchievementRules.unlocked(by: [.moved, .spawned(value: 2)], in: .classic).isEmpty)
    }

    @Test("Taş eşikleri sırayla açılır")
    func tileThresholds() {
        #expect(AchievementRules.unlocked(by: [.reachedTile(256)], in: .classic).isEmpty)
        #expect(AchievementRules.unlocked(by: [.reachedTile(512)], in: .classic) == [.club512])
        #expect(AchievementRules.unlocked(by: [.reachedTile(1024)], in: .connect) == [.club512, .master1024])
        #expect(AchievementRules.unlocked(by: [.won], in: .classic) == [.master2048])
        #expect(AchievementRules.unlocked(by: [.reachedTile(2048)], in: .classic) == [.club512, .master1024, .master2048])
    }

    @Test("Drop Legend yalnızca Drop Mode'da 1024 ile açılır")
    func dropLegend() {
        #expect(!AchievementRules.unlocked(by: [.reachedTile(1024)], in: .classic).contains(.dropLegend))
        #expect(AchievementRules.unlocked(by: [.reachedTile(1024)], in: .drop).contains(.dropLegend))
        #expect(!AchievementRules.unlocked(by: [.reachedTile(512)], in: .drop).contains(.dropLegend))
    }

    @Test("Chain Master: Connect'te 6, Drop'ta 4 halka")
    func chainMaster() {
        #expect(AchievementRules.unlocked(by: [.chain(length: 5)], in: .connect).isEmpty)
        #expect(AchievementRules.unlocked(by: [.chain(length: 6)], in: .connect) == [.chainMaster])
        #expect(AchievementRules.unlocked(by: [.chain(length: 3)], in: .drop).isEmpty)
        #expect(AchievementRules.unlocked(by: [.chain(length: 4)], in: .drop) == [.chainMaster])
        #expect(AchievementRules.unlocked(by: [.chain(length: 9)], in: .classic).isEmpty)
    }

    @Test("Zaten açık olanlar tekrar dönmez")
    func excluding() {
        let result = AchievementRules.unlocked(
            by: [.merged(value: 1024, count: 2), .reachedTile(1024)], in: .classic,
            excluding: [.firstMerge, .club512]
        )
        #expect(result == [.master1024])
    }

    @Test("Oyun özeti kaçan başarımları telafi eder")
    func fromSummary() {
        #expect(AchievementRules.unlocked(by: summary(.drop, highest: 1024, chain: 4)) == [.firstMerge, .club512, .master1024, .chainMaster, .dropLegend])
        #expect(AchievementRules.unlocked(by: summary(.classic, highest: 64, merges: 0)).isEmpty)
        #expect(AchievementRules.unlocked(by: summary(.connect, highest: 128, won: true)) == [.firstMerge, .master2048])
    }
}

@Suite("Başarım merkezi")
@MainActor
struct AchievementCenterTests {
    @Test("Açılan başarım kaydedilir, bildirim kuyruğa girer")
    func unlockAndBanner() {
        let dir = tempDir()
        let center = AchievementCenter(directory: dir, now: { Date(timeIntervalSince1970: 1_000) })
        center.gameEvents([.merged(value: 512, count: 2), .reachedTile(512)], in: .classic)
        #expect(center.isUnlocked(.firstMerge))
        #expect(center.isUnlocked(.club512))
        #expect(center.unlocked[.firstMerge] == Date(timeIntervalSince1970: 1_000))
        #expect(center.banner == .firstMerge)
        center.dismissBanner()
        #expect(center.banner == .club512)
        center.dismissBanner()
        #expect(center.banner == nil)

        // Aynı olaylar tekrar bildirim üretmez.
        center.gameEvents([.merged(value: 512, count: 2)], in: .classic)
        #expect(center.banner == nil)

        // Diskten geri yüklenir.
        let reloaded = AchievementCenter(directory: dir)
        #expect(reloaded.unlocked == center.unlocked)
        #expect(reloaded.unlockedCount == 2)
        #expect(reloaded.totalCount == 6)
    }

    @Test("Sıfırlama her şeyi siler")
    func reset() {
        let dir = tempDir()
        let center = AchievementCenter(directory: dir)
        center.gameFinished(summary(.classic, highest: 2048, won: true))
        #expect(center.unlockedCount == 4)
        center.reset()
        #expect(center.unlockedCount == 0)
        #expect(center.banner == nil)
        #expect(AchievementCenter(directory: dir).unlockedCount == 0)
    }

    @Test("Bozuk dosya yok sayılır")
    func corruptFile() throws {
        let dir = tempDir()
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Data("{bozuk".utf8).write(to: dir.appendingPathComponent("achievements.json"))
        let center = AchievementCenter(directory: dir)
        #expect(center.unlockedCount == 0)
    }
}

@Suite("Günlük hedef")
@MainActor
struct DailyGoalTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Istanbul")!
        return calendar
    }

    private func day(_ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: d, hour: hour))!
    }

    @Test("Puan kazançları bugüne eklenir; oyunlar sayılır")
    func accumulates() {
        var now = day(20)
        let goal = DailyGoalTracker(directory: tempDir(), target: 1_000, calendar: calendar, now: { now })
        goal.gameEvents([.merged(value: 8, count: 2), .scoreChanged(total: 8, delta: 8)], in: .classic)
        goal.gameEvents([.scoreChanged(total: 600, delta: 592)], in: .drop)
        goal.gameFinished(summary(.classic, highest: 64))
        #expect(goal.today == DayProgress(score: 600, games: 1, merges: 1))
        #expect(goal.todayFraction == 0.6)
        #expect(!goal.isTodayComplete)
        now = day(21, hour: 0)
        #expect(goal.today == DayProgress())
    }

    @Test("Seri: hedefe ulaşılan art arda günler")
    func streak() {
        var now = day(18)
        let dir = tempDir()
        let goal = DailyGoalTracker(directory: dir, target: 100, calendar: calendar, now: { now })
        goal.gameEvents([.scoreChanged(total: 100, delta: 100)], in: .classic)   // 18
        now = day(19)
        goal.gameEvents([.scoreChanged(total: 150, delta: 150)], in: .classic)   // 19
        now = day(20)
        #expect(goal.streak == 2)          // bugün henüz tamamlanmadı: dünden geriye
        goal.gameEvents([.scoreChanged(total: 40, delta: 40)], in: .classic)
        #expect(goal.streak == 2)
        goal.gameEvents([.scoreChanged(total: 100, delta: 60)], in: .classic)
        #expect(goal.streak == 3)
        now = day(22)
        #expect(goal.streak == 0)          // 21 boş geçti

        let reloaded = DailyGoalTracker(directory: dir, target: 100, calendar: calendar, now: { now })
        #expect(reloaded.days == goal.days)
        #expect(reloaded.recentDays(7).count == 7)
        #expect(reloaded.recentDays(7).last?.progress == DayProgress())
        #expect(reloaded.recentDays(7)[2].progress.score == 100)   // 18 Aralık
    }

    @Test("Gün anahtarı yerel takvime göre")
    func keys() {
        let goal = DailyGoalTracker(directory: tempDir(), calendar: calendar, now: { Date() })
        #expect(goal.key(for: day(5, hour: 23)) == "2026-12-05")
        #expect(goal.key(for: day(6, hour: 0)) == "2026-12-06")
    }
}
