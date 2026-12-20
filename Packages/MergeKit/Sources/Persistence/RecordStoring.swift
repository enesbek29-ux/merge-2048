import Foundation
import MergeCore

/// Mod bazında özet: en iyi skor, en yüksek taş, toplamlar.
public struct ModeSummaryValue: Equatable, Sendable {
    public var gameID: GameID
    public var bestScore: Int
    public var highestTile: Int
    public var gamesPlayed: Int
    public var gamesWon: Int
    public var totalMerges: Int
    public var totalScore: Int

    public init(
        gameID: GameID,
        bestScore: Int = 0,
        highestTile: Int = 0,
        gamesPlayed: Int = 0,
        gamesWon: Int = 0,
        totalMerges: Int = 0,
        totalScore: Int = 0
    ) {
        self.gameID = gameID
        self.bestScore = bestScore
        self.highestTile = highestTile
        self.gamesPlayed = gamesPlayed
        self.gamesWon = gamesWon
        self.totalMerges = totalMerges
        self.totalScore = totalScore
    }

    /// Oyun başına ortalama skor (saklanmaz, hesaplanır).
    public var averageScore: Double {
        gamesPlayed == 0 ? 0 : Double(totalScore) / Double(gamesPlayed)
    }

    /// Biten bir oyunu özete ekler.
    public mutating func record(_ game: GameSummary) {
        precondition(game.gameID == gameID, "Özet başka bir moda ait")
        gamesPlayed += 1
        if game.won { gamesWon += 1 }
        totalMerges += game.mergeCount
        totalScore += game.score
        bestScore = max(bestScore, game.score)
        highestTile = max(highestTile, game.highestTile)
    }
}

/// Biten oyunları ve skorları saklayan depo.
///
/// Uygulamada SwiftData ile (`SwiftDataRecordStore`), testlerde bellekte
/// (`InMemoryRecordStore`) çalışır. Oyun ekranları yalnızca bu protokolü bilir.
@MainActor
public protocol RecordStoring: AnyObject {
    func summary(for gameID: GameID) -> ModeSummaryValue
    func record(_ game: GameSummary)
    /// Oyun sürerken best skoru güncel tutmak için (oyun bitmeden).
    func updateBestScoreIfHigher(_ score: Int, for gameID: GameID)
    func recentGames(limit: Int, gameID: GameID?) -> [GameSummary]
    /// Tüm oyun kayıtlarını ve özetleri siler (Ayarlar → İstatistikleri sıfırla).
    func removeAll()
}

/// Bellekte çalışan depo; testler ve SwiftUI önizlemeleri için.
@MainActor
public final class InMemoryRecordStore: RecordStoring {
    public private(set) var games: [GameSummary] = []
    private var summaries: [GameID: ModeSummaryValue] = [:]

    public init() {}

    public func summary(for gameID: GameID) -> ModeSummaryValue {
        summaries[gameID] ?? ModeSummaryValue(gameID: gameID)
    }

    public func record(_ game: GameSummary) {
        games.append(game)
        var summary = summary(for: game.gameID)
        summary.record(game)
        summaries[game.gameID] = summary
    }

    public func updateBestScoreIfHigher(_ score: Int, for gameID: GameID) {
        var summary = summary(for: gameID)
        guard score > summary.bestScore else { return }
        summary.bestScore = score
        summaries[gameID] = summary
    }

    public func recentGames(limit: Int, gameID: GameID?) -> [GameSummary] {
        let filtered = gameID.map { id in games.filter { $0.gameID == id } } ?? games
        return Array(filtered.sorted { $0.endedAt > $1.endedAt }.prefix(limit))
    }

    public func removeAll() {
        games = []
        summaries = [:]
    }
}
