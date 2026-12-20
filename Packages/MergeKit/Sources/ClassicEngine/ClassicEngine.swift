import MergeCore

/// Classic 2048 hamlesi.
public enum ClassicAction: Sendable, Equatable {
    case swipe(Direction)
}

/// Classic 2048 oyun motoru: 4x4 tahta, kaydır-birleştir kuralları.
///
/// Saf Swift'tir; arayüzden, kayıttan ve diğer modlardan bağımsızdır.
public struct ClassicEngine: GameEngine {
    public typealias State = ClassicState
    public typealias Action = ClassicAction

    public static let winningValue = 2048
    /// Yeni taşın 4 olma olasılığı (geri kalanı 2).
    public static let fourProbability = 0.1
    public static let startingTileCount = 2

    public private(set) var state: ClassicState
    /// Son hamleden önceki durum (1 seviye Undo).
    public private(set) var undoState: ClassicState?
    /// Son başarılı hamlenin ayrıntısı (animasyon için).
    public private(set) var lastOutcome: ClassicMoveOutcome?

    // MARK: - Kurulum

    /// Verilen üreteçle yeni bir oyun başlatır (iki rastgele taş).
    public init(rng: SeededRandom = .system(), size: Int = Board.classicSize) {
        self.state = Self.newGameState(rng: rng, size: size)
        self.undoState = nil
    }

    public init(seed: UInt64) {
        self.init(rng: SeededRandom(seed: seed))
    }

    /// Kayıttan veya testten belirli bir durumu yükler.
    public init(state: ClassicState, undoState: ClassicState? = nil) {
        self.state = state
        self.undoState = undoState
    }

    // MARK: - GameEngine

    public var canUndo: Bool { undoState != nil }

    public mutating func apply(_ action: ClassicAction) -> [GameEvent] {
        switch action {
        case .swipe(let direction):
            return move(direction)?.events ?? []
        }
    }

    @discardableResult
    public mutating func undo() -> Bool {
        guard let previous = undoState else { return false }
        state = previous
        undoState = nil
        lastOutcome = nil
        return true
    }

    // MARK: - Hamle

    /// Kaydırma uygular. Hiçbir taş yer değiştirmezse veya oyun bittiyse `nil` döner
    /// ve durum değişmez (yeni taş da eklenmez).
    @discardableResult
    public mutating func move(_ direction: Direction) -> ClassicMoveOutcome? {
        guard !state.isGameOver else { return nil }

        var next = state
        var moves: [ClassicMoveOutcome.TileMove] = []
        var merges: [ClassicMoveOutcome.TileMerge] = []

        for line in state.board.lines(toward: direction) {
            let result = SlideResolver.resolve(line.map { state.board[$0] })
            guard result.changed else { continue }
            for (offset, position) in line.enumerated() {
                next.board[position] = result.tiles[offset]
            }
            moves += result.movements.map {
                .init(tileID: $0.tileID, from: line[$0.from], to: line[$0.to])
            }
            merges += result.merges.map {
                .init(survivorID: $0.survivorID, consumedID: $0.consumedID, at: line[$0.at], value: $0.value)
            }
        }

        guard !moves.isEmpty || !merges.isEmpty else { return nil }

        var events: [GameEvent] = [.moved]

        let gained = merges.reduce(0) { $0 + $1.value }
        next.score += gained
        next.moveCount += 1
        next.mergeCount += merges.count
        for merge in merges {
            events.append(.merged(value: merge.value, count: 2))
        }
        if gained > 0 {
            events.append(.scoreChanged(total: next.score, delta: gained))
        }

        let spawn = Self.spawnTile(in: &next)
        if let spawn {
            events.append(.spawned(value: spawn.tile.value))
        }

        let newHighest = next.board.highestValue
        if newHighest > next.highestTile {
            next.highestTile = newHighest
            events.append(.reachedTile(newHighest))
        }
        if !next.hasWon && newHighest >= Self.winningValue {
            next.hasWon = true
            events.append(.won)
        }
        if !Self.hasAvailableMoves(next.board) {
            next.isGameOver = true
            events.append(.gameOver)
        }

        undoState = state
        state = next
        let outcome = ClassicMoveOutcome(
            direction: direction,
            moves: moves,
            merges: merges,
            spawned: spawn,
            scoreGained: gained,
            events: events
        )
        lastOutcome = outcome
        return outcome
    }

    /// Yeni oyun başlatır. Undo geçmişi silinir. Üreteç kaldığı yerden devam eder,
    /// böylece her yeni oyun farklı başlar.
    public mutating func restart() {
        state = Self.newGameState(rng: state.rng, size: state.board.size)
        undoState = nil
        lastOutcome = nil
    }

    // MARK: - Kurallar

    /// Tahtada boş hücre veya birleşebilecek komşu taş var mı?
    public static func hasAvailableMoves(_ board: Board) -> Bool {
        if !board.emptyPositions.isEmpty { return true }
        for position in board.allPositions {
            guard let value = board[position]?.value else { continue }
            let right = Position(row: position.row, column: position.column + 1)
            let below = Position(row: position.row + 1, column: position.column)
            if board.contains(right), board[right]?.value == value { return true }
            if board.contains(below), board[below]?.value == value { return true }
        }
        return false
    }

    static func newGameState(rng: SeededRandom, size: Int) -> ClassicState {
        var state = ClassicState(board: Board(size: size), nextTileID: 1, rng: rng)
        for _ in 0..<startingTileCount {
            spawnTile(in: &state)
        }
        state.highestTile = state.board.highestValue
        return state
    }

    /// Rastgele boş bir hücreye 2 (%90) veya 4 (%10) değerli taş ekler.
    @discardableResult
    static func spawnTile(in state: inout ClassicState) -> ClassicMoveOutcome.Spawn? {
        let empty = state.board.emptyPositions
        guard !empty.isEmpty else { return nil }
        let index = Int.random(in: 0..<empty.count, using: &state.rng)
        let roll = Double.random(in: 0..<1, using: &state.rng)
        let value = roll < fourProbability ? 4 : 2
        let tile = Tile(id: state.nextTileID, value: value)
        state.nextTileID += 1
        state.board[empty[index]] = tile
        return .init(tile: tile, at: empty[index])
    }
}
