import MergeCore

/// Connect 2248'in kaydedilebilir tam durumu.
public struct ConnectState: Codable, Equatable, Sendable {
    public var grid: ConnectGrid
    public var score: Int
    public var moveCount: Int
    public var mergeCount: Int
    public var highestTile: Int
    /// Bu oyundaki en uzun bağlantı (taş sayısı).
    public var longestChain: Int
    /// Kazanma hedefine (2048) bu oyunda ulaşıldı mı? Oyun devam eder.
    public var hasWon: Bool
    public var isGameOver: Bool
    public var nextTileID: Int
    public var rng: SeededRandom

    public init(
        grid: ConnectGrid,
        score: Int = 0,
        moveCount: Int = 0,
        mergeCount: Int = 0,
        highestTile: Int? = nil,
        longestChain: Int = 0,
        hasWon: Bool = false,
        isGameOver: Bool = false,
        nextTileID: Int? = nil,
        rng: SeededRandom
    ) {
        self.grid = grid
        self.score = score
        self.moveCount = moveCount
        self.mergeCount = mergeCount
        self.highestTile = highestTile ?? grid.highestValue
        self.longestChain = longestChain
        self.hasWon = hasWon
        self.isGameOver = isGameOver
        self.nextTileID = nextTileID ?? ((grid.cells.compactMap { $0?.id }.max() ?? 0) + 1)
        self.rng = rng
    }
}

/// Bir bağlantının ayrıntısı (animasyon için).
public struct ConnectMoveOutcome: Equatable, Sendable {
    public struct Fall: Equatable, Sendable {
        public let tileID: Int
        public let from: Cell
        public let to: Cell
    }

    public struct Spawn: Equatable, Sendable {
        public let tile: ConnectTile
        public let at: Cell
        /// Taşın tahtanın üstünden kaç hücre yukarıdan düşmeye başladığı.
        public let dropRows: Int
    }

    public let path: [Cell]
    /// Bağlantıdan tüketilen taşların kimlikleri (sonuç taşı hariç).
    public let consumedIDs: [Int]
    /// Sonuç taşının kimliği (bağlantının son taşı, değeri bir üst seviyeye çıkar).
    public let resultID: Int
    public let resultValue: Int
    /// Sonuç taşının birleşme anındaki hücresi (düşmeden önce).
    public let resultCell: Cell
    public let falls: [Fall]
    public let spawns: [Spawn]
    public let basePoints: Int
    public let bonusPoints: Int
    public let events: [GameEvent]

    public var scoreGained: Int { basePoints + bonusPoints }
}
