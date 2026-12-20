import Foundation
import MergeCore
import Persistence
@testable import StatsFeature
import Testing

@Suite("İstatistik hesapları")
@MainActor
struct StatsSnapshotTests {
    private func game(_ id: GameID, score: Int, highest: Int, won: Bool = false, at minute: Double, length: Double = 120, chain: Int = 0) -> GameSummary {
        GameSummary(
            gameID: id,
            startedAt: Date(timeIntervalSince1970: minute * 60),
            endedAt: Date(timeIntervalSince1970: minute * 60 + length),
            score: score, highestTile: highest, mergeCount: score / 10, moveCount: 20, longestChain: chain, won: won
        )
    }

    private func store() -> InMemoryRecordStore {
        let records = InMemoryRecordStore()
        records.record(game(.classic, score: 1_000, highest: 128, at: 0))
        records.record(game(.classic, score: 3_000, highest: 2048, won: true, at: 10))
        records.record(game(.connect, score: 2_000, highest: 256, at: 20, chain: 7))
        records.record(game(.drop, score: 500, highest: 64, at: 30, length: 60, chain: 3))
        return records
    }

    @Test("Tümü filtresi bütün modları toplar")
    func all() {
        let s = StatsSnapshot.make(records: store(), filter: .all)
        #expect(s.gamesPlayed == 4)
        #expect(s.gamesWon == 1)
        #expect(s.bestScore == 3_000)
        #expect(s.highestTile == 2048)
        #expect(s.totalScore == 6_500)
        #expect(s.averageScore == 1_625)
        #expect(s.winRate == 0.25)
        #expect(s.totalPlayTime == 420)
        #expect(s.longestChain == 7)
        #expect(s.recent.map(\.score) == [1_000, 3_000, 2_000, 500])   // eskiden yeniye
        #expect(s.recent.map(\.index) == [1, 2, 3, 4])
    }

    @Test("Mod filtresi yalnızca o modu sayar")
    func filtered() {
        let s = StatsSnapshot.make(records: store(), filter: .classic)
        #expect(s.gamesPlayed == 2)
        #expect(s.bestScore == 3_000)
        #expect(s.recent.allSatisfy { $0.gameID == .classic })
        let drop = StatsSnapshot.make(records: store(), filter: .drop)
        #expect(drop.gamesPlayed == 1)
        #expect(drop.longestChain == 3)
    }

    @Test("Kayıt yoksa boş; sıfırlama her şeyi temizler")
    func emptyAndReset() {
        #expect(StatsSnapshot.make(records: InMemoryRecordStore(), filter: .all).isEmpty)
        let records = store()
        records.removeAll()
        let s = StatsSnapshot.make(records: records, filter: .all)
        #expect(s.isEmpty)
        #expect(s.recent.isEmpty)
        #expect(s.averageScore == 0)
    }
}
