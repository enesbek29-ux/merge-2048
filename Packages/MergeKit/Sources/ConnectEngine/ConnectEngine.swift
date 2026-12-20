import MergeCore

/// Connect 2248 hamlesi: parmak kalktığında tamamlanan bağlantı.
public enum ConnectAction: Sendable, Equatable {
    case connect([Cell])
}

/// Connect 2248 oyun motoru.
///
/// Oyuncu aynı değerli komşu taşları (8 yön) birbirine bağlar. Bağlantı en az
/// iki taştır; uzunluğu ne olursa olsun sonuç bir üst seviyedir (2+2+2 → 4).
/// Sonuç taşı bağlantının son hücresinde oluşur, diğer hücreler boşalır, taşlar
/// aşağı düşer ve üstten yeni taşlar gelir. Saf Swift'tir; arayüzden bağımsızdır.
public struct ConnectEngine: GameEngine {
    public typealias State = ConnectState
    public typealias Action = ConnectAction

    public static let winningValue = 2048
    /// Yeni oyunda geçerli hamlesi olan bir tahta bulmak için en fazla deneme.
    static let maxBoardAttempts = 50

    public private(set) var state: ConnectState
    public private(set) var undoState: ConnectState?
    public private(set) var lastOutcome: ConnectMoveOutcome?

    // MARK: - Kurulum

    public init(rng: SeededRandom = .system(), size: Int = ConnectGrid.defaultSize) {
        self.state = Self.newGameState(rng: rng, size: size)
    }

    public init(seed: UInt64) {
        self.init(rng: SeededRandom(seed: seed))
    }

    public init(state: ConnectState, undoState: ConnectState? = nil) {
        self.state = state
        self.undoState = undoState
    }

    // MARK: - GameEngine

    public var canUndo: Bool { undoState != nil }

    public mutating func apply(_ action: ConnectAction) -> [GameEvent] {
        switch action {
        case .connect(let path):
            return connect(path)?.events ?? []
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

    /// Bağlantıyı uygular. Geçersiz bağlantı veya biten oyunda `nil` döner, durum değişmez.
    @discardableResult
    public mutating func connect(_ path: [Cell]) -> ConnectMoveOutcome? {
        guard !state.isGameOver,
              case .success(let value) = PathValidator.validate(path, in: state.grid),
              let last = path.last,
              let resultTile = state.grid[last] else { return nil }

        var next = state
        let resultValue = value * 2
        let consumed = path.dropLast().compactMap { next.grid[$0]?.id }

        // 1. Birleşme: son hücre bir üst seviyeye çıkar, diğerleri boşalır.
        for cell in path.dropLast() {
            next.grid[cell] = nil
        }
        next.grid[last] = ConnectTile(id: resultTile.id, value: resultValue)

        // 2. Düşme ve doldurma.
        let falls = Self.applyGravity(to: &next.grid)
        let spawns = Self.refill(&next)

        // 3. Skor ve sayaçlar.
        let points = ConnectScoring.points(resultValue: resultValue, length: path.count)
        next.score += points.base + points.bonus
        next.moveCount += 1
        next.mergeCount += 1
        next.longestChain = max(next.longestChain, path.count)

        var events: [GameEvent] = [
            .moved,
            .merged(value: resultValue, count: path.count),
            .chain(length: path.count),
            .scoreChanged(total: next.score, delta: points.base + points.bonus),
        ]
        events += spawns.map { .spawned(value: $0.tile.value) }

        let newHighest = next.grid.highestValue
        if newHighest > next.highestTile {
            next.highestTile = newHighest
            events.append(.reachedTile(newHighest))
        }
        if !next.hasWon && newHighest >= Self.winningValue {
            next.hasWon = true
            events.append(.won)
        }
        if !Self.hasAvailableMoves(next.grid) {
            next.isGameOver = true
            events.append(.gameOver)
        }

        undoState = state
        state = next
        let outcome = ConnectMoveOutcome(
            path: path,
            consumedIDs: consumed,
            resultID: resultTile.id,
            resultValue: resultValue,
            resultCell: last,
            falls: falls,
            spawns: spawns,
            basePoints: points.base,
            bonusPoints: points.bonus,
            events: events
        )
        lastOutcome = outcome
        return outcome
    }

    public mutating func restart() {
        state = Self.newGameState(rng: state.rng, size: state.grid.size)
        undoState = nil
        lastOutcome = nil
    }

    // MARK: - Kurallar

    /// Tahtada aynı değerli iki komşu taş (8 yön) var mı?
    public static func hasAvailableMoves(_ grid: ConnectGrid) -> Bool {
        for (cell, tile) in grid.occupied {
            for neighbor in grid.neighbors(of: cell) where grid[neighbor]?.value == tile.value {
                return true
            }
        }
        return false
    }

    /// Yeni gelebilecek değerler ve ağırlıkları. Tahtadaki en yüksek değer büyüdükçe
    /// daha büyük taşlar da gelmeye başlar; küçük değerler her zaman daha olasıdır.
    ///  • En yüksek < 256: 2, 4, 8
    ///  • Sonra en üst değer, en yüksek taşın 1/32'si olur (ör. 1024 → 2…32).
    public static func spawnPool(highest: Int) -> [(value: Int, weight: Int)] {
        let top = max(8, highest / 32)
        var values: [Int] = []
        var v = 2
        while v <= top {
            values.append(v)
            v *= 2
        }
        let count = values.count
        return values.enumerated().map { index, value in (value, count - index) }
    }

    static func randomSpawnValue(highest: Int, rng: inout SeededRandom) -> Int {
        let pool = spawnPool(highest: highest)
        let total = pool.reduce(0) { $0 + $1.weight }
        var roll = Int.random(in: 0..<total, using: &rng)
        for entry in pool {
            if roll < entry.weight { return entry.value }
            roll -= entry.weight
        }
        return pool.last?.value ?? 2
    }

    /// Taşları sütun sütun aşağı kaydırır (sıra korunur).
    static func applyGravity(to grid: inout ConnectGrid) -> [ConnectMoveOutcome.Fall] {
        var falls: [ConnectMoveOutcome.Fall] = []
        for column in 0..<grid.size {
            var writeRow = grid.size - 1
            for row in stride(from: grid.size - 1, through: 0, by: -1) {
                let cell = Cell(row: row, column: column)
                guard let tile = grid[cell] else { continue }
                if row != writeRow {
                    let target = Cell(row: writeRow, column: column)
                    grid[target] = tile
                    grid[cell] = nil
                    falls.append(.init(tileID: tile.id, from: cell, to: target))
                }
                writeRow -= 1
            }
        }
        return falls
    }

    /// Boş hücreleri üstten yeni taşlarla doldurur.
    static func refill(_ state: inout ConnectState) -> [ConnectMoveOutcome.Spawn] {
        var spawns: [ConnectMoveOutcome.Spawn] = []
        let highest = state.grid.highestValue
        for column in 0..<state.grid.size {
            let empty = (0..<state.grid.size).filter { state.grid[Cell(row: $0, column: column)] == nil }
            for row in empty {
                let value = randomSpawnValue(highest: highest, rng: &state.rng)
                let tile = ConnectTile(id: state.nextTileID, value: value)
                state.nextTileID += 1
                let cell = Cell(row: row, column: column)
                state.grid[cell] = tile
                spawns.append(.init(tile: tile, at: cell, dropRows: empty.count))
            }
        }
        return spawns
    }

    static func newGameState(rng: SeededRandom, size: Int) -> ConnectState {
        var state = ConnectState(grid: ConnectGrid(size: size), nextTileID: 1, rng: rng)
        for _ in 0..<maxBoardAttempts {
            state.grid = ConnectGrid(size: size)
            _ = refill(&state)
            if hasAvailableMoves(state.grid) { break }
        }
        state.highestTile = state.grid.highestValue
        state.isGameOver = !hasAvailableMoves(state.grid)
        return state
    }
}
