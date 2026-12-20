import MergeCore

/// Drop Mode hamlesi: bloğu verilen yatay konumdan bırak.
public enum DropAction: Sendable, Equatable {
    case drop(x: Double)
}

/// Drop Mode oyun motoru: kurallar + fizik.
///
/// Oyuncu üstteki bloğu yatay olarak konumlar ve bırakır. Bloklar düşer, çarpışır;
/// aynı değerli iki blok temas edince birleşip bir üst değere çıkar. Birleşme yeni
/// temaslara yol açarsa zincirleme birleşmeler olur. Tehlike çizgisinin üstünde
/// uzun süre kalan blok oyunu bitirir.
public struct DropEngine: GameEngine {
    public typealias State = DropState
    public typealias Action = DropAction

    public static let winningValue = 2048

    public private(set) var state: DropState
    /// Son bırakmadan önceki durum (1 seviye Undo).
    public private(set) var undoState: DropState?
    /// Son `advance` çağrısında olan birleşmeler (animasyon için).
    public private(set) var recentMerges: [DropMerge] = []

    // MARK: - Kurulum

    public init(rng: SeededRandom = .system(), config: DropConfig = .standard) {
        self.state = Self.newGameState(rng: rng, config: config)
    }

    public init(seed: UInt64, config: DropConfig = .standard) {
        self.init(rng: SeededRandom(seed: seed), config: config)
    }

    public init(state: DropState, undoState: DropState? = nil) {
        self.state = state
        self.undoState = undoState
    }

    // MARK: - GameEngine

    public var canUndo: Bool { undoState != nil }

    public mutating func apply(_ action: DropAction) -> [GameEvent] {
        switch action {
        case .drop(let x):
            return drop(at: x) ?? []
        }
    }

    @discardableResult
    public mutating func undo() -> Bool {
        guard let previous = undoState else { return false }
        state = previous
        undoState = nil
        recentMerges = []
        return true
    }

    // MARK: - Bırakma

    /// Bırakmaya izin var mı? (Oyun sürüyor ve son bırakmadan beri yeterli süre geçti.)
    public var canDrop: Bool {
        !state.isGameOver && state.time - state.lastDropTime >= state.config.dropCooldown
    }

    /// Bırakılacak bloğun yarıçapı (önizleme için).
    public var currentRadius: Double { state.config.radius(for: state.currentValue) }

    /// Bırakma konumunu oyun alanı içine sıkıştırır.
    public func clampedDropX(_ x: Double) -> Double {
        let r = currentRadius
        return min(max(x, r), state.config.width - r)
    }

    @discardableResult
    public mutating func drop(at x: Double) -> [GameEvent]? {
        guard canDrop else { return nil }
        let previous = state
        let value = state.currentValue
        let body = DropBody(
            id: state.nextBodyID,
            value: value,
            x: clampedDropX(x),
            y: state.config.dropY,
            radius: state.config.radius(for: value)
        )
        state.nextBodyID += 1
        state.bodies.append(body)
        state.currentValue = state.nextValue
        state.nextValue = Self.randomSpawnValue(highest: state.highestTile, rng: &state.rng)
        state.moveCount += 1
        state.chainCount = 0
        state.lastDropTime = state.time
        undoState = previous
        recentMerges = []
        return [.moved, .spawned(value: value)]
    }

    // MARK: - Zaman

    /// Fiziği `seconds` kadar ilerletir (sabit adımlarla). Olan olayları döndürür.
    /// Uzun duraklamalardan sonra "sıçrama" olmaması için tek çağrıda en fazla 0,1 sn işlenir.
    @discardableResult
    public mutating func advance(by seconds: Double) -> [GameEvent] {
        recentMerges = []
        guard !state.isGameOver, seconds > 0 else { return [] }
        state.accumulator += min(seconds, 0.1)
        var events: [GameEvent] = []
        let dt = state.config.timeStep
        while state.accumulator >= dt && !state.isGameOver {
            state.accumulator -= dt
            events += substep()
        }
        return events
    }

    /// Tek bir sabit fizik adımı.
    mutating func substep() -> [GameEvent] {
        let config = state.config
        state.time += config.timeStep
        // Önce birleşmeler (önceki adımın temaslarına göre), sonra fizik: böylece
        // büyüyen sonuç bloğunun çakışmaları aynı adımda çözülür ve dışarıya
        // her zaman çakışması çözülmüş bir durum görünür.
        var events = resolveMerges()
        CirclePhysics.step(&state.bodies, config: config)

        // Tehlike çizgisi.
        var overLimit = false
        for index in state.bodies.indices {
            let body = state.bodies[index]
            if body.age > config.dangerGrace && body.y - body.radius < config.dangerY {
                state.bodies[index].dangerTime += config.timeStep
                if state.bodies[index].dangerTime >= config.dangerLimit { overLimit = true }
            } else {
                state.bodies[index].dangerTime = 0
            }
        }
        if overLimit {
            state.isGameOver = true
            events.append(.gameOver)
        }
        return events
    }

    /// Temas eden eş değerli blokları hakem kararıyla birleştirir.
    mutating func resolveMerges() -> [GameEvent] {
        let config = state.config
        let bodies = state.bodies
        var contacts: [MergeArbiter.Contact] = []
        if bodies.count > 1 {
            for i in 0..<(bodies.count - 1) {
                for j in (i + 1)..<bodies.count where bodies[i].value == bodies[j].value {
                    let gap = CirclePhysics.gap(bodies[i], bodies[j])
                    if gap <= config.contactSlop {
                        contacts.append(.init(a: bodies[i].id, b: bodies[j].id, gap: gap))
                    }
                }
            }
        }
        let chosen = MergeArbiter.select(contacts)
        guard !chosen.isEmpty else { return [] }

        var events: [GameEvent] = []
        var byID = Dictionary(uniqueKeysWithValues: state.bodies.map { ($0.id, $0) })
        var removed = Set<Int>()
        var added: [DropBody] = []

        for contact in chosen {
            guard let a = byID[contact.a], let b = byID[contact.b] else { continue }
            let value = a.value * 2
            // Sonuç, iki bloğun ağırlık merkezinde, alttaki bloğa biraz daha yakın oluşur.
            let lowerIsB = b.y > a.y
            let weightLower = abs(a.y - b.y) < 0.05 ? 0.5 : 0.6
            let lx = lowerIsB ? b.x : a.x, ly = lowerIsB ? b.y : a.y
            let ux = lowerIsB ? a.x : b.x, uy = lowerIsB ? a.y : b.y
            var result = DropBody(
                id: state.nextBodyID,
                value: value,
                x: lx * weightLower + ux * (1 - weightLower),
                y: ly * weightLower + uy * (1 - weightLower),
                radius: config.radius(for: value)
            )
            state.nextBodyID += 1
            result.vx = (a.vx + b.vx) / 2
            result.vy = min(a.vy, b.vy) - 2   // hafif yukarı "pop"
            result.age = config.dangerGrace   // birleşme sonucu yeni muafiyet almaz; tehlike sayacı sıfırdan başlar
            removed.insert(a.id)
            removed.insert(b.id)
            byID[a.id] = nil
            byID[b.id] = nil
            added.append(result)

            state.chainCount += 1
            state.mergeCount += 1
            let chainIndex = state.chainCount
            let points = value + value * (chainIndex - 1) / 2
            state.score += points
            state.longestChain = max(state.longestChain, chainIndex)

            recentMerges.append(DropMerge(
                consumedIDs: [a.id, b.id], resultID: result.id, value: value,
                x: result.x, y: result.y, chainIndex: chainIndex, points: points
            ))
            events.append(.merged(value: value, count: 2))
            if chainIndex >= 2 { events.append(.chain(length: chainIndex)) }
            events.append(.scoreChanged(total: state.score, delta: points))

            if value > state.highestTile {
                state.highestTile = value
                events.append(.reachedTile(value))
            }
            if !state.hasWon && value >= Self.winningValue {
                state.hasWon = true
                events.append(.won)
            }
        }

        state.bodies.removeAll { removed.contains($0.id) }
        state.bodies += added
        return events
    }

    // MARK: - Yeni oyun

    public mutating func restart() {
        state = Self.newGameState(rng: state.rng, config: state.config)
        undoState = nil
        recentMerges = []
    }

    /// Gelebilecek blok değerleri ve ağırlıkları: başta 2, 4, 8; en yüksek blok büyüdükçe
    /// 16 ve 32 de gelmeye başlar. Küçük değerler her zaman daha olasıdır.
    public static func spawnPool(highest: Int) -> [(value: Int, weight: Int)] {
        let top = min(32, max(8, highest / 16))
        var values: [Int] = []
        var v = 2
        while v <= top {
            values.append(v)
            v *= 2
        }
        return values.enumerated().map { ($1, values.count - $0) }
    }

    static func randomSpawnValue(highest: Int, rng: inout SeededRandom) -> Int {
        let pool = spawnPool(highest: highest)
        let total = pool.reduce(0) { $0 + $1.weight }
        var roll = Int.random(in: 0..<total, using: &rng)
        for entry in pool {
            if roll < entry.weight { return entry.value }
            roll -= entry.weight
        }
        return 2
    }

    static func newGameState(rng: SeededRandom, config: DropConfig) -> DropState {
        var state = DropState(config: config, rng: rng)
        state.currentValue = randomSpawnValue(highest: 0, rng: &state.rng)
        state.nextValue = randomSpawnValue(highest: 0, rng: &state.rng)
        return state
    }
}
