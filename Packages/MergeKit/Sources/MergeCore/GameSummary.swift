import Foundation

/// Biten (veya yeniden başlatılan) bir oyunun özeti.
///
/// Feature katmanı motor durumundan bu özeti üretir; kayıt ve istatistik
/// sistemi yalnızca bu tipi görür, hiçbir motorun iç yapısını bilmez.
public struct GameSummary: Codable, Equatable, Sendable {
    public var gameID: GameID
    public var startedAt: Date
    public var endedAt: Date
    public var score: Int
    public var highestTile: Int
    public var mergeCount: Int
    public var moveCount: Int
    public var longestChain: Int
    public var won: Bool

    public init(
        gameID: GameID,
        startedAt: Date,
        endedAt: Date,
        score: Int,
        highestTile: Int,
        mergeCount: Int,
        moveCount: Int,
        longestChain: Int = 0,
        won: Bool
    ) {
        self.gameID = gameID
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.score = score
        self.highestTile = highestTile
        self.mergeCount = mergeCount
        self.moveCount = moveCount
        self.longestChain = longestChain
        self.won = won
    }

    public var duration: TimeInterval { endedAt.timeIntervalSince(startedAt) }
}
