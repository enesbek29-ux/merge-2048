import Foundation
import Feedback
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

    /// Oyun olaylarını dinleyen servisler; her oyun ViewModel'ine verilir.
    var observers: [any GameEventObserver] { [achievements, dailyGoal, feedback] }

    init(
        snapshots: SnapshotStore,
        records: any RecordStoring,
        settings: AppSettings,
        achievements: AchievementCenter,
        dailyGoal: DailyGoalTracker
    ) {
        self.snapshots = snapshots
        self.records = records
        self.settings = settings
        self.achievements = achievements
        self.dailyGoal = dailyGoal
        self.feedback = FeedbackCenter(settings: settings)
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
                dailyGoal: DailyGoalTracker(directory: progress)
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
