import Foundation
import Observation
import Persistence

/// Uygulama genelindeki servisler. Bir kez oluşturulur ve ortama enjekte edilir.
@MainActor
@Observable
final class AppEnvironment {
    let snapshots: SnapshotStore
    let records: any RecordStoring

    init(snapshots: SnapshotStore, records: any RecordStoring) {
        self.snapshots = snapshots
        self.records = records
    }

    static func live() -> AppEnvironment {
        let arguments = ProcessInfo.processInfo.arguments
        // UI testleri her çalıştırmada temiz bir kayıt klasörüyle başlar.
        if arguments.contains("-ui-testing") {
            let root = FileManager.default.temporaryDirectory.appendingPathComponent("UITests", isDirectory: true)
            if arguments.contains("-reset-data") {
                try? FileManager.default.removeItem(at: root)
            }
            return AppEnvironment(snapshots: SnapshotStore(rootDirectory: root), records: InMemoryRecordStore())
        }

        let records: any RecordStoring
        do {
            records = try SwiftDataRecordStore()
        } catch {
            // Veritabanı açılamazsa oyun yine oynanabilir olmalı; istatistikler bu oturumda bellekte tutulur.
            assertionFailure("SwiftData açılamadı: \(error)")
            records = InMemoryRecordStore()
        }
        return AppEnvironment(snapshots: SnapshotStore(), records: records)
    }
}
