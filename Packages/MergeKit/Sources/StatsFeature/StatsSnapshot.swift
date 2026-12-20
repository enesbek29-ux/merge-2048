import Foundation
import MergeCore
import Persistence

/// İstatistik ekranındaki mod filtresi.
public enum StatsFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case classic
    case connect
    case drop

    public var id: String { rawValue }

    public var gameID: GameID? {
        switch self {
        case .all: nil
        case .classic: .classic
        case .connect: .connect
        case .drop: .drop
        }
    }

    /// Yerelleştirme anahtarı.
    public var title: String {
        switch self {
        case .all: "All"
        case .classic: "Classic"
        case .connect: "Connect"
        case .drop: "Drop"
        }
    }
}

/// Grafikte bir oyun.
public struct StatsPoint: Identifiable, Equatable, Sendable {
    public let id: Int
    public let index: Int
    public let score: Int
    public let gameID: GameID
    public let date: Date
}

/// Seçili filtre için hesaplanmış istatistikler.
public struct StatsSnapshot: Equatable, Sendable {
    public var gamesPlayed = 0
    public var gamesWon = 0
    public var bestScore = 0
    public var highestTile = 0
    public var totalMerges = 0
    public var totalScore = 0
    public var totalPlayTime: TimeInterval = 0
    public var longestChain = 0
    /// Son oyunlar, eskiden yeniye (grafik).
    public var recent: [StatsPoint] = []

    public init() {}

    public var averageScore: Int {
        gamesPlayed == 0 ? 0 : totalScore / gamesPlayed
    }

    public var winRate: Double {
        gamesPlayed == 0 ? 0 : Double(gamesWon) / Double(gamesPlayed)
    }

    public var isEmpty: Bool { gamesPlayed == 0 && bestScore == 0 }

    /// Grafikte gösterilecek en fazla oyun.
    public static let chartLimit = 30
    /// Oyun süresi için taranan en fazla kayıt.
    static let historyLimit = 1_000

    @MainActor
    public static func make(records: any RecordStoring, filter: StatsFilter) -> StatsSnapshot {
        let ids = filter.gameID.map { [$0] } ?? GameID.allCases
        var snapshot = StatsSnapshot()
        for id in ids {
            let summary = records.summary(for: id)
            snapshot.gamesPlayed += summary.gamesPlayed
            snapshot.gamesWon += summary.gamesWon
            snapshot.bestScore = max(snapshot.bestScore, summary.bestScore)
            snapshot.highestTile = max(snapshot.highestTile, summary.highestTile)
            snapshot.totalMerges += summary.totalMerges
            snapshot.totalScore += summary.totalScore
        }
        let history = records.recentGames(limit: historyLimit, gameID: filter.gameID)
        snapshot.totalPlayTime = history.reduce(0) { $0 + max(0, $1.duration) }
        snapshot.longestChain = history.map(\.longestChain).max() ?? 0
        let chart = history.prefix(chartLimit).reversed()
        snapshot.recent = chart.enumerated().map { index, game in
            StatsPoint(id: index, index: index + 1, score: game.score, gameID: game.gameID, date: game.endedAt)
        }
        return snapshot
    }
}
