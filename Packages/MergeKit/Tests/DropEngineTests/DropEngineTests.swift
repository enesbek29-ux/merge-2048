@testable import DropEngine
import Foundation
import MergeCore
import Testing

// MARK: - Yardımcılar

private func makeEngine(
    _ specs: [(value: Int, x: Double, y: Double)],
    config: DropConfig = .standard,
    age: Double = 0,
    seed: UInt64 = 7
) -> DropEngine {
    var state = DropState(config: config, rng: SeededRandom(seed: seed))
    for spec in specs {
        var body = DropBody(
            id: state.nextBodyID, value: spec.value, x: spec.x, y: spec.y,
            radius: config.radius(for: spec.value)
        )
        body.age = age
        state.bodies.append(body)
        state.nextBodyID += 1
        state.highestTile = max(state.highestTile, spec.value)
    }
    return DropEngine(state: state)
}

/// Motoru `seconds` kadar, gerçek bir ekran gibi 1/60 sn'lik karelerle ilerletir.
@discardableResult
private func run(_ engine: inout DropEngine, seconds: Double) -> [GameEvent] {
    var events: [GameEvent] = []
    var t = 0.0
    while t < seconds {
        events += engine.advance(by: 1.0 / 60.0)
        t += 1.0 / 60.0
    }
    return events
}

private func floorY(_ value: Int, _ config: DropConfig = .standard) -> Double {
    config.height - config.radius(for: value)
}

// MARK: - Kurallar

@Suite("DropEngine – kurallar")
struct DropEngineRuleTests {
    @Test("Yeni oyun boş başlar; sıradaki bloklar 2, 4 veya 8")
    func newGame() {
        for seed in UInt64(0)..<200 {
            let e = DropEngine(seed: seed)
            #expect(e.state.bodies.isEmpty)
            #expect([2, 4, 8].contains(e.state.currentValue))
            #expect([2, 4, 8].contains(e.state.nextValue))
            #expect(e.state.score == 0)
            #expect(!e.state.isGameOver)
            #expect(!e.canUndo)
        }
    }

    @Test("Bırakılan blok sıradakini öne alır ve duvarların içine sıkıştırılır")
    func dropRotatesAndClamps() {
        var e = DropEngine(seed: 3)
        let current = e.state.currentValue
        let next = e.state.nextValue
        let events = e.drop(at: -50)
        #expect(events == [.moved, .spawned(value: current)])
        #expect(e.state.bodies.count == 1)
        let body = e.state.bodies[0]
        #expect(body.value == current)
        #expect(body.x == body.radius)
        #expect(e.state.currentValue == next)

        run(&e, seconds: 0.5)
        e.drop(at: 999)
        let right = e.state.bodies.last!
        #expect(right.x == e.state.config.width - right.radius)
    }

    @Test("İki bırakma arasında bekleme süresi uygulanır")
    func cooldown() {
        var e = DropEngine(seed: 1)
        let first = e.drop(at: 4.5)
        #expect(first != nil)
        #expect(!e.canDrop)
        let blocked = e.drop(at: 4.5)
        #expect(blocked == nil)
        #expect(e.state.bodies.count == 1)
        run(&e, seconds: e.state.config.dropCooldown + 0.02)
        #expect(e.canDrop)
        let second = e.drop(at: 2)
        #expect(second != nil)
    }

    @Test("Blok düşer ve zeminde durur")
    func fallsAndRests() {
        var e = makeEngine([(64, 4.5, 2)])
        run(&e, seconds: 3)
        let body = e.state.bodies[0]
        #expect(abs(body.y - floorY(64)) < 0.01)
        #expect(body.speed < 0.5)
        #expect(abs(body.x - 4.5) < 0.01)
    }

    @Test("Temas eden iki eş blok birleşir; puan sonuç değeri kadardır")
    func mergeTwo() {
        let r = DropConfig.standard.radius(for: 4)
        var e = makeEngine([(4, 3, floorY(4)), (4, 3 + 2 * r, floorY(4))])
        let events = e.advance(by: 1.0 / 60.0)
        #expect(e.state.bodies.count == 1)
        #expect(e.state.bodies[0].value == 8)
        #expect(e.state.score == 8)
        #expect(e.state.mergeCount == 1)
        #expect(e.state.highestTile == 8)
        #expect(events.contains(.merged(value: 8, count: 2)))
        #expect(events.contains(.scoreChanged(total: 8, delta: 8)))
        #expect(events.contains(.reachedTile(8)))
        #expect(e.recentMerges.count == 1)
    }

    @Test("Farklı değerli bloklar birleşmez")
    func differentValuesDoNotMerge() {
        let r4 = DropConfig.standard.radius(for: 4)
        let r8 = DropConfig.standard.radius(for: 8)
        var e = makeEngine([(4, 3, floorY(4)), (8, 3 + r4 + r8, floorY(8))])
        run(&e, seconds: 1)
        #expect(e.state.bodies.map(\.value).sorted() == [4, 8])
        #expect(e.state.score == 0)
    }

    @Test("Üç eş blok aynı anda temas etse de bir blok iki kez tüketilmez")
    func noDoubleMerge() {
        let r = DropConfig.standard.radius(for: 16)
        var e = makeEngine([
            (16, 2, floorY(16)), (16, 2 + 2 * r, floorY(16)), (16, 2 + 4 * r, floorY(16)),
        ])
        e.advance(by: 1.0 / 60.0)
        let values = e.state.bodies.map(\.value).sorted()
        #expect(values == [16, 32])
        let consumed = e.recentMerges.flatMap(\.consumedIDs)
        #expect(Set(consumed).count == consumed.count)
        #expect(e.state.score == 32)
    }

    @Test("Birleşme yeni bir temas doğurursa zincir oluşur ve bonus verir")
    func chainMerge() {
        let config = DropConfig.standard
        let r4 = config.radius(for: 4)
        let r8 = config.radius(for: 8)
        // 4 + 4 yan yana zeminde, ortalarının üstünden bir 8 düşüyor:
        // önce 8 oluşur, düşen 8 onun üstüne iner, sonra 8 + 8 = 16.
        var e = makeEngine([
            (4, 2, floorY(4)), (4, 2 + 2 * r4, floorY(4)), (8, 2 + r4, floorY(8) - 2 * r8 - 0.6),
        ])
        let events = run(&e, seconds: 2)
        #expect(e.state.bodies.count == 1)
        #expect(e.state.bodies[0].value == 16)
        #expect(e.state.longestChain == 2)
        #expect(events.contains(.chain(length: 2)))
        // 8 (1. birleşme) + 16 + 16/2 (2. halka bonusu) = 32
        #expect(e.state.score == 8 + 16 + 8)
    }

    @Test("Yeni bırakma zincir sayacını sıfırlar")
    func chainResetsOnDrop() {
        let r = DropConfig.standard.radius(for: 4)
        var e = makeEngine([(4, 3, floorY(4)), (4, 3 + 2 * r, floorY(4))])
        e.advance(by: 1.0 / 60.0)
        #expect(e.state.chainCount == 1)
        e.drop(at: 7)
        #expect(e.state.chainCount == 0)
        #expect(e.state.longestChain == 1)
    }

    @Test("2048'e ulaşınca bir kez kazanılır, oyun devam eder")
    func winOnce() {
        let r = DropConfig.standard.radius(for: 1024)
        var e = makeEngine([(1024, r, floorY(1024)), (1024, 3 * r, floorY(1024))])
        let events = e.advance(by: 1.0 / 60.0)
        #expect(e.state.hasWon)
        #expect(events.filter { $0 == .won }.count == 1)
        #expect(!e.state.isGameOver)
        #expect(e.canDrop)
    }

    @Test("Tehlike çizgisinin üstünde süre dolunca oyun biter")
    func gameOver() {
        var config = DropConfig.standard
        config.dangerY = config.height - 0.1   // zemindeki blok bile çizginin üstünde sayılır
        var e = makeEngine([(2, 4.5, floorY(2, config))], config: config, age: 5)
        run(&e, seconds: config.dangerLimit - 0.2)
        #expect(!e.state.isGameOver)
        let events = run(&e, seconds: 0.4)
        #expect(e.state.isGameOver)
        #expect(events.contains(.gameOver))
        #expect(!e.canDrop)
        let late = e.drop(at: 3)
        #expect(late == nil)
        // Bitmiş oyunda zaman ilerlemez.
        let frozen = e.state
        e.advance(by: 1)
        #expect(e.state == frozen)
    }

    @Test("Yeni bırakılan blok tehlike muafiyetine sahiptir")
    func dangerGrace() {
        var e = DropEngine(seed: 9)
        e.drop(at: 4.5)
        run(&e, seconds: 3)
        #expect(!e.state.isGameOver)
        #expect(e.state.bodies.allSatisfy { $0.dangerTime == 0 })
    }

    @Test("Tehlike sayacı çizgi altına inince sıfırlanır")
    func dangerResets() {
        var e = makeEngine([(2, 4.5, 0.6)], age: 5)
        e.advance(by: 1.0 / 60.0)
        #expect(e.state.bodies[0].dangerTime > 0)
        run(&e, seconds: 1.5)
        #expect(e.state.bodies[0].dangerTime == 0)
        #expect(!e.state.isGameOver)
    }

    @Test("Undo son bırakmayı geri alır; tek seviyedir")
    func undo() {
        var e = DropEngine(seed: 11)
        let before = e.state
        e.drop(at: 4)
        run(&e, seconds: 1)
        #expect(e.canUndo)
        let undone = e.undo()
        #expect(undone)
        #expect(e.state == before)
        #expect(!e.canUndo)
        let undoneAgain = e.undo()
        #expect(!undoneAgain)
        // Geri alınan bırakma aynı sıradaki bloğu tekrar getirir (yeniden zar atılmaz).
        e.drop(at: 4)
        #expect(e.state.bodies[0].value == before.currentValue)
        #expect(e.state.currentValue == before.nextValue)
    }

    @Test("Restart yeni bir oyun başlatır")
    func restart() {
        var e = DropEngine(seed: 2)
        e.drop(at: 4)
        run(&e, seconds: 1)
        e.restart()
        #expect(e.state.bodies.isEmpty)
        #expect(e.state.score == 0)
        #expect(!e.canUndo)
    }

    @Test("Gelen blok havuzu en yüksek bloğa göre genişler")
    func spawnPool() {
        #expect(DropEngine.spawnPool(highest: 0).map(\.value) == [2, 4, 8])
        #expect(DropEngine.spawnPool(highest: 128).map(\.value) == [2, 4, 8])
        #expect(DropEngine.spawnPool(highest: 256).map(\.value) == [2, 4, 8, 16])
        #expect(DropEngine.spawnPool(highest: 8192).map(\.value) == [2, 4, 8, 16, 32])
        let weights = DropEngine.spawnPool(highest: 1024).map(\.weight)
        #expect(weights == weights.sorted(by: >))
    }

    @Test("Yarıçap değerle büyür ve sınırlıdır")
    func radii() {
        let c = DropConfig.standard
        var last = 0.0
        var v = 2
        while v <= 1 << 16 {
            let r = c.radius(for: v)
            #expect(r >= last)
            #expect(r <= 1.75)
            last = r
            v *= 2
        }
        #expect(c.radius(for: 4) > c.radius(for: 2))
    }
}

// MARK: - Hakem

@Suite("MergeArbiter")
struct MergeArbiterTests {
    @Test("En yakın çift önce seçilir; her blok bir kez kullanılır")
    func greedy() {
        let contacts = [
            MergeArbiter.Contact(a: 1, b: 2, gap: 0.01),
            MergeArbiter.Contact(a: 3, b: 2, gap: -0.02),
            MergeArbiter.Contact(a: 3, b: 4, gap: 0.0),
            MergeArbiter.Contact(a: 5, b: 1, gap: 0.02),
        ]
        let chosen = MergeArbiter.select(contacts)
        #expect(chosen.map { [$0.a, $0.b] } == [[2, 3], [1, 5]])
    }

    @Test("Eşit uzaklıkta küçük kimlik önce gelir")
    func tieBreak() {
        let chosen = MergeArbiter.select([
            .init(a: 4, b: 5, gap: 0),
            .init(a: 1, b: 4, gap: 0),
        ])
        #expect(chosen.map { [$0.a, $0.b] } == [[1, 4]])
    }
}

// MARK: - Fizik değişmezleri ve rastgele oyunlar

@Suite("DropEngine – fizik ve kararlılık")
struct DropEnginePhysicsTests {
    /// Rastgele bir oyunu oynar; her karede fizik değişmezlerini kontrol eder.
    private func playout(seed: UInt64, maxDrops: Int, check: (DropEngine) -> Void) -> DropEngine {
        var e = DropEngine(seed: seed)
        var rng = SeededRandom(seed: seed &* 31 &+ 5)
        var drops = 0
        var frames = 0
        while !e.state.isGameOver && drops < maxDrops && frames < 60 * 600 {
            if e.canDrop && frames % 33 == 0 {
                e.drop(at: Double.random(in: 0...e.state.config.width, using: &rng))
                drops += 1
            }
            e.advance(by: 1.0 / 60.0)
            frames += 1
            check(e)
        }
        return e
    }

    @Test("Bloklar duvardan taşmaz ve derin iç içe geçmez", arguments: [UInt64(1), 2, 3, 4, 5, 6])
    func invariants(seed: UInt64) {
        var worstOverlap = 0.0
        var outOfBounds = 0
        var nonFinite = 0
        var worstDetail = ""
        let e = playout(seed: seed, maxDrops: 160) { e in
            let c = e.state.config
            let bodies = e.state.bodies
            for b in bodies {
                if b.x < b.radius - 1e-6 || b.x > c.width - b.radius + 1e-6 || b.y > c.height - b.radius + 1e-6 {
                    outOfBounds += 1
                }
                if !(b.x.isFinite && b.y.isFinite && b.vx.isFinite && b.vy.isFinite) { nonFinite += 1 }
            }
            for i in bodies.indices {
                for j in bodies.indices where j > i {
                    let overlap = -CirclePhysics.gap(bodies[i], bodies[j])
                    let relative = overlap / min(bodies[i].radius, bodies[j].radius)
                    if relative > worstOverlap { worstOverlap = relative; worstDetail = "\(bodies[i].value)/\(bodies[j].value) n=\(bodies.count) t=\(e.state.time)" }
                }
            }
        }
        #expect(outOfBounds == 0)
        #expect(nonFinite == 0)
        #expect(worstOverlap < 0.35, "en kötü iç içe geçme oranı: \(worstOverlap) \(worstDetail)")
        #expect(e.state.moveCount > 10)
        // Skor kayıtlarla tutarlı.
        #expect(e.state.score >= e.state.mergeCount * 4)
        #expect(e.state.highestTile >= (e.state.bodies.map(\.value).max() ?? 0))
    }

    @Test("Aynı tohum ve aynı hamleler birebir aynı sonucu verir")
    func determinism() {
        let a = playout(seed: 42, maxDrops: 60) { _ in }
        let b = playout(seed: 42, maxDrops: 60) { _ in }
        #expect(a.state == b.state)
        let c = playout(seed: 43, maxDrops: 60) { _ in }
        #expect(a.state != c.state)
    }

    @Test("Durum JSON'a yazılıp geri okununca oyun aynen sürer")
    func codableResume() throws {
        var original = playout(seed: 8, maxDrops: 25) { _ in }
        let data = try JSONEncoder().encode(original.state)
        let decoded = try JSONDecoder().decode(DropState.self, from: data)
        #expect(decoded == original.state)

        var resumed = DropEngine(state: decoded)
        for _ in 0..<120 {
            original.advance(by: 1.0 / 60.0)
            resumed.advance(by: 1.0 / 60.0)
        }
        #expect(original.state == resumed.state)
    }

    @Test("Uzun bir duraklama sonrası tek adımda en fazla 0,1 sn işlenir")
    func clampsLongFrames() {
        var e = makeEngine([(2, 4.5, 2)])
        let t0 = e.state.time
        e.advance(by: 5)
        #expect(e.state.time - t0 <= 0.1 + 1e-9)
    }

    @Test("Durgun yığın zamanla sakinleşir")
    func stackSettles() {
        var e = DropEngine(seed: 77)
        var rng = SeededRandom(seed: 1)
        for _ in 0..<14 {
            e.drop(at: Double.random(in: 1...8, using: &rng))
            run(&e, seconds: 0.6)
        }
        run(&e, seconds: 4)
        let maxSpeed = e.state.bodies.map(\.speed).max() ?? 0
        #expect(maxSpeed < 1.0, "en hızlı blok: \(maxSpeed)")
    }
}
