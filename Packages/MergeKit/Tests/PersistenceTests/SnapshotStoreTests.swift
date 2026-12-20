import Foundation
import MergeCore
@testable import Persistence
import Testing

@Suite("SnapshotStore")
struct SnapshotStoreTests {
    struct Sample: Codable, Equatable {
        var board: [Int]
        var score: Int
    }

    private func makeStore() -> SnapshotStore {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("SnapshotStoreTests-\(UUID().uuidString)", isDirectory: true)
        return SnapshotStore(rootDirectory: root)
    }

    @Test("Kaydedilen durum birebir geri yüklenir")
    func roundTrip() throws {
        let store = makeStore()
        let sample = Sample(board: [2, 4, 0, 8], score: 128)
        try store.save(sample, for: .classic)
        guard case .loaded(let loaded) = store.load(Sample.self, for: .classic) else {
            Issue.record("Kayıt yüklenemedi"); return
        }
        #expect(loaded == sample)
    }

    @Test("Kayıt yoksa boş döner")
    func empty() {
        let store = makeStore()
        guard case .empty = store.load(Sample.self, for: .classic) else {
            Issue.record("Boş bekleniyordu"); return
        }
    }

    @Test("Her mod kendi dosyasına yazar; birinin silinmesi diğerini etkilemez")
    func isolationBetweenModes() throws {
        let store = makeStore()
        try store.save(Sample(board: [1], score: 1), for: .classic)
        try store.save(Sample(board: [2], score: 2), for: .connect)
        #expect(store.fileURL(for: .classic) != store.fileURL(for: .connect))
        store.delete(for: .classic)
        #expect(!store.hasSnapshot(for: .classic))
        guard case .loaded(let other) = store.load(Sample.self, for: .connect) else {
            Issue.record("Connect kaydı etkilenmemeliydi"); return
        }
        #expect(other.score == 2)
    }

    @Test("Bozuk dosya karantinaya alınır, diğer modlar etkilenmez")
    func corruptedFileIsQuarantined() throws {
        let store = makeStore()
        try store.save(Sample(board: [2], score: 2), for: .drop)
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        try Data("bu json değil".utf8).write(to: store.fileURL(for: .classic))

        guard case .corrupted(let quarantined) = store.load(Sample.self, for: .classic) else {
            Issue.record("Bozuk kayıt bekleniyordu"); return
        }
        #expect(quarantined != nil)
        #expect(!store.hasSnapshot(for: .classic))
        guard case .loaded = store.load(Sample.self, for: .drop) else {
            Issue.record("Drop kaydı etkilenmemeliydi"); return
        }
    }

    @Test("Başka bir moda ait dosya yüklenmez")
    func wrongGameIDRejected() throws {
        let store = makeStore()
        try store.save(Sample(board: [2], score: 2), for: .connect)
        try FileManager.default.copyItem(at: store.fileURL(for: .connect), to: store.fileURL(for: .classic))
        guard case .corrupted = store.load(Sample.self, for: .classic) else {
            Issue.record("Yanlış mod kimliği reddedilmeliydi"); return
        }
    }

    @Test("Üzerine yazma son durumu saklar")
    func overwrite() throws {
        let store = makeStore()
        try store.save(Sample(board: [2], score: 2), for: .classic)
        try store.save(Sample(board: [4], score: 4), for: .classic)
        guard case .loaded(let loaded) = store.load(Sample.self, for: .classic) else {
            Issue.record("Yüklenemedi"); return
        }
        #expect(loaded.score == 4)
    }
}

@Suite("ModeSummaryValue ve InMemoryRecordStore")
@MainActor
struct RecordStoreTests {
    private func game(_ id: GameID, score: Int, tile: Int, won: Bool, end: TimeInterval) -> GameSummary {
        GameSummary(
            gameID: id, startedAt: Date(timeIntervalSince1970: end - 60), endedAt: Date(timeIntervalSince1970: end),
            score: score, highestTile: tile, mergeCount: 10, moveCount: 20, won: won
        )
    }

    @Test("Özet en iyi skoru, toplamları ve ortalamayı doğru hesaplar")
    func summary() {
        let store = InMemoryRecordStore()
        store.record(game(.classic, score: 100, tile: 64, won: false, end: 1))
        store.record(game(.classic, score: 300, tile: 256, won: true, end: 2))
        store.record(game(.connect, score: 999, tile: 512, won: false, end: 3))
        let classic = store.summary(for: .classic)
        #expect(classic.bestScore == 300)
        #expect(classic.highestTile == 256)
        #expect(classic.gamesPlayed == 2)
        #expect(classic.gamesWon == 1)
        #expect(classic.totalMerges == 20)
        #expect(classic.averageScore == 200)
        #expect(store.summary(for: .drop).gamesPlayed == 0)
    }

    @Test("Best skor yalnızca daha yüksekse güncellenir")
    func bestScore() {
        let store = InMemoryRecordStore()
        store.updateBestScoreIfHigher(50, for: .classic)
        store.updateBestScoreIfHigher(30, for: .classic)
        #expect(store.summary(for: .classic).bestScore == 50)
        #expect(store.summary(for: .connect).bestScore == 0)
    }

    @Test("Son oyunlar yeniden eskiye, mod filtresiyle")
    func recent() {
        let store = InMemoryRecordStore()
        store.record(game(.classic, score: 1, tile: 4, won: false, end: 10))
        store.record(game(.connect, score: 2, tile: 4, won: false, end: 20))
        store.record(game(.classic, score: 3, tile: 4, won: false, end: 30))
        #expect(store.recentGames(limit: 10, gameID: nil).map(\.score) == [3, 2, 1])
        #expect(store.recentGames(limit: 10, gameID: .classic).map(\.score) == [3, 1])
        #expect(store.recentGames(limit: 1, gameID: nil).map(\.score) == [3])
    }
}
