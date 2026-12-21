import Foundation
import Feedback
import Leaderboards
import MergeCore
import Observation
import Persistence
import Preferences
import Progression

/// Uygulama genelindeki servisler. Bir kez oluşturulur ve ortama enjekte edilir.
@MainActor
@Observable
final class AppEnvironment {
    let snapshots: SnapshotStore
    let records: any RecordStoring
    let settings: AppSettings
    let achievements: AchievementCenter
    let dailyGoal: DailyGoalTracker
    let feedback: FeedbackCenter
    let leaderboards: LeaderboardCenter
    private let gameKit: GameKitReporter?

    /// Game Center girişi tamamlandı mı? (Ana sayfadaki sıralama kartı bunu izler.)
    private(set) var isGameCenterReady = false

    /// Oyun olaylarını dinleyen servisler; her oyun ViewModel'ine verilir.
    var observers: [any GameEventObserver] { [achievements, dailyGoal, feedback, leaderboards] }

    init(
        snapshots: SnapshotStore,
        records: any RecordStoring,
        settings: AppSettings,
        achievements: AchievementCenter,
        dailyGoal: DailyGoalTracker,
        useGameCenter: Bool = true
    ) {
        self.snapshots = snapshots
        self.records = records
        self.settings = settings
        self.achievements = achievements
        self.dailyGoal = dailyGoal
        self.feedback = FeedbackCenter(settings: settings)
        let gameKit = useGameCenter ? GameKitReporter() : nil
        self.gameKit = gameKit
        self.leaderboards = LeaderboardCenter(
            reporter: gameKit ?? OfflineReporter(),
            isEnabled: { [settings] in settings.gameCenterEnabled }
        )
    }

    /// Açılışta bir kez çağrılır. Kullanıcı Ayarlar'dan kapattıysa giriş istenmez.
    func startGameCenter() {
        guard let gameKit, settings.gameCenterEnabled else { return }
        gameKit.authenticate { [weak self] in
            guard let self else { return }
            self.isGameCenterReady = gameKit.isAuthenticated
            Task { await self.leaderboards.flush() }
        }
    }

    static func live() -> AppEnvironment {
        let arguments = ProcessInfo.processInfo.arguments
        // UI testleri her çalıştırmada temiz bir kayıt klasörüyle başlar.
        if arguments.contains("-ui-testing") {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("UITests", isDirectory: true)
            if arguments.contains("-reset-data") {
                try? FileManager.default.removeItem(at: root)
                UserDefaults().removePersistentDomain(forName: "UITests")
            }
            let defaults = UserDefaults(suiteName: "UITests") ?? .standard
            let progress = root.appendingPathComponent("Progress", isDirectory: true)
            return AppEnvironment(
                snapshots: SnapshotStore(rootDirectory: root),
                records: InMemoryRecordStore(),
                settings: AppSettings(defaults: defaults),
                achievements: AchievementCenter(directory: progress),
                dailyGoal: DailyGoalTracker(directory: progress),
                useGameCenter: false
            )
        }

        let records: any RecordStoring
        do {
            records = try SwiftDataRecordStore()
        } catch {
            // Veritabanı açılamazsa oyun yine oynanabilir olmalı; istatistikler bu oturumda bellekte tutulur.
            assertionFailure("SwiftData açılamadı: \(error)")
            records = InMemoryRecordStore()
        }
        return AppEnvironment(
            snapshots: SnapshotStore(),
            records: records,
            settings: AppSettings(),
            achievements: AchievementCenter(),
            dailyGoal: DailyGoalTracker()
        )
    }
}
