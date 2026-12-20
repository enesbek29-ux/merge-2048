import MergeCore

/// Classic 2048'in kaydedilebilir tam durumu.
public struct ClassicState: Codable, Equatable, Sendable {
    public var board: Board
    public var score: Int
    public var moveCount: Int
    public var mergeCount: Int
    public var highestTile: Int
    /// 2048 taşına bu oyunda ulaşıldı mı? Ulaşıldıktan sonra oyun devam eder.
    public var hasWon: Bool
    public var isGameOver: Bool
    /// Bir sonraki yeni taşa verilecek kimlik.
    public var nextTileID: Int
    /// Rastgele üretecin durumu; Undo'nun yeni taşı değiştirmemesi için durumla birlikte saklanır.
    public var rng: SeededRandom

    public init(
        board: Board,
        score: Int = 0,
        moveCount: Int = 0,
        mergeCount: Int = 0,
        highestTile: Int? = nil,
        hasWon: Bool = false,
        isGameOver: Bool = false,
        nextTileID: Int? = nil,
        rng: SeededRandom
    ) {
        self.board = board
        self.score = score
        self.moveCount = moveCount
        self.mergeCount = mergeCount
        self.highestTile = highestTile ?? board.highestValue
        self.hasWon = hasWon
        self.isGameOver = isGameOver
        self.nextTileID = nextTileID ?? ((board.cells.compactMap { $0?.id }.max() ?? 0) + 1)
        self.rng = rng
    }
}
