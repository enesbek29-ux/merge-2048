@testable import ConnectEngine
import Foundation
import MergeCore
import Testing

@Suite("ConnectEngine – kurallar")
struct ConnectEngineTests {
    private func c(_ r: Int, _ k: Int) -> Cell { Cell(row: r, column: k) }

    private func engine(_ values: [[Int]], seed: UInt64 = 1) -> ConnectEngine {
        ConnectEngine(state: ConnectState(grid: ConnectGrid(values: values), rng: SeededRandom(seed: seed)))
    }

    private let sample: [[Int]] = [
        [2, 2, 4, 8, 8],
        [2, 4, 4, 8, 16],
        [4, 2, 2, 16, 16],
        [8, 8, 2, 32, 2],
        [16, 4, 4, 2, 2],
    ]

    @Test("Yeni oyun 5x5, tamamen dolu ve en az bir hamlesi var")
    func newGame() {
        for seed in UInt64(0)..<300 {
            let e = ConnectEngine(seed: seed)
            #expect(e.state.grid.size == 5)
            #expect(e.state.grid.occupied.count == 25)
            #expect(ConnectEngine.hasAvailableMoves(e.state.grid))
            #expect(!e.state.isGameOver)
            #expect(e.state.grid.cells.compactMap { $0?.value }.allSatisfy { [2, 4, 8].contains($0) })
        }
    }

    @Test("İki taş birleşince sonuç iki katıdır ve son hücrede oluşur")
    func mergeTwo() {
        var e = engine(sample)
        let outcome = e.connect([c(4, 3), c(4, 4)])!
        #expect(outcome.resultValue == 4)
        #expect(outcome.resultCell == c(4, 4))
        // En alt satırdaki sonuç taşı düşmez, yerinde kalır.
        #expect(e.state.grid[c(4, 4)]?.value == 4)
        #expect(e.state.grid[c(4, 4)]?.id == outcome.resultID)
    }

    @Test("Üç ve daha fazla taş da bir üst seviyeye çıkar (2+2+2 → 4)", arguments: [2, 3, 4])
    func longChainIsNextLevel(length: Int) {
        let values: [[Int]] = [
            [2, 2, 2, 2, 8],
            [16, 32, 64, 128, 256],
            [16, 32, 64, 128, 256],
            [16, 32, 64, 128, 256],
            [16, 32, 64, 128, 256],
        ]
        var e = engine(values)
        let path = (0..<length).map { c(0, $0) }
        let outcome = e.connect(path)!
        #expect(outcome.resultValue == 4)
        #expect(outcome.consumedIDs.count == length - 1)
    }

    @Test("Skor: temel puan + zincir bonusu", arguments: [
        (2, 4, 0), (3, 4, 2), (4, 4, 4), (5, 4, 6),
    ])
    func scoring(length: Int, base: Int, bonus: Int) {
        let points = ConnectScoring.points(resultValue: 4, length: length)
        #expect(points.base == base)
        #expect(points.bonus == bonus)
    }

    @Test("Hamle skoru ve olayları doğru")
    func moveEvents() {
        var e = engine(sample)
        let events = e.apply(.connect([c(0, 0), c(0, 1), c(1, 0)]))
        #expect(e.state.score == 4 + 2)
        #expect(events.contains(.merged(value: 4, count: 3)))
        #expect(events.contains(.chain(length: 3)))
        #expect(events.contains(.scoreChanged(total: 6, delta: 6)))
        #expect(e.state.longestChain == 3)
        #expect(e.state.moveCount == 1)
    }

    @Test("Geçersiz bağlantı durumu değiştirmez")
    func invalidRejected() {
        var e = engine(sample)
        let before = e.state
        for path in [[c(0, 0)], [c(0, 0), c(2, 2)], [c(0, 1), c(0, 2)], [c(0, 0), c(0, 1), c(0, 0)]] {
            let events = e.apply(.connect(path))
            #expect(events.isEmpty)
        }
        #expect(e.state == before)
        #expect(!e.canUndo)
    }

    @Test("Birleşmeden sonra boşluklar düşmeyle ve yeni taşlarla dolar")
    func gravityAndRefill() {
        var e = engine(sample)
        // Sütun 0'ın en üstündeki iki 2: (0,0) ve (1,0); sonuç (1,0)'da 4.
        let outcome = e.connect([c(0, 0), c(1, 0)])!
        #expect(e.state.grid.occupied.count == 25, "Tahta yeniden tamamen dolu olmalı")
        #expect(outcome.spawns.count == 1)
        #expect(outcome.spawns.first?.at == c(0, 0))
        #expect(e.state.grid[c(1, 0)]?.value == 4)
    }

    @Test("Ortadaki boşluğun üstündeki taşlar aşağı kayar")
    func fallOrder() {
        var e = engine([
            [8, 16, 32, 64, 128],
            [4, 16, 32, 64, 128],
            [2, 256, 512, 1024, 4],
            [2, 256, 512, 1024, 4],
            [16, 8, 4, 2, 32],
        ])
        let top = e.state.grid[c(0, 0)]!
        let second = e.state.grid[c(1, 0)]!
        // (2,0) ve (3,0)'daki 2'ler birleşir; sonuç (3,0)'da kalır, (2,0) boşalır.
        let outcome = e.connect([c(2, 0), c(3, 0)])!
        #expect(e.state.grid[c(3, 0)]?.value == 4)
        #expect(e.state.grid[c(2, 0)]?.id == second.id)
        #expect(e.state.grid[c(1, 0)]?.id == top.id)
        #expect(outcome.falls.contains(.init(tileID: second.id, from: c(1, 0), to: c(2, 0))))
        #expect(outcome.falls.contains(.init(tileID: top.id, from: c(0, 0), to: c(1, 0))))
        #expect(outcome.spawns.map(\.at) == [c(0, 0)])
    }

    @Test("Hamle kalmayınca oyun biter")
    func noMoves() {
        let dead = ConnectGrid(values: [
            [2, 4, 2, 4, 2],
            [8, 16, 8, 16, 8],
            [2, 4, 2, 4, 2],
            [8, 16, 8, 16, 8],
            [2, 4, 2, 4, 2],
        ])
        #expect(!ConnectEngine.hasAvailableMoves(dead))
        let alive = ConnectGrid(values: [
            [2, 4, 2, 4, 2],
            [8, 16, 8, 16, 8],
            [2, 4, 2, 4, 2],
            [8, 16, 8, 16, 8],
            [2, 4, 2, 4, 4],
        ])
        #expect(ConnectEngine.hasAvailableMoves(alive))
        let diagonalOnly = ConnectGrid(values: [
            [2, 4, 8],
            [16, 2, 32],
            [64, 128, 256],
        ])
        #expect(ConnectEngine.hasAvailableMoves(diagonalOnly), "Çapraz komşu da hamledir")
    }

    @Test("Oyun bittikten sonra bağlantı kabul edilmez")
    func noMovesAfterGameOver() {
        var state = ConnectState(grid: ConnectGrid(values: sample), rng: SeededRandom(seed: 1))
        state.isGameOver = true
        var e = ConnectEngine(state: state)
        let events = e.apply(.connect([c(0, 0), c(0, 1)]))
        #expect(events.isEmpty)
    }

    @Test("2048'e ulaşınca bir kez 'won' olayı gelir")
    func win() {
        var e = engine([
            [1024, 1024, 2, 4, 8],
            [16, 32, 64, 128, 256],
            [16, 32, 64, 128, 256],
            [16, 32, 64, 128, 256],
            [16, 32, 64, 128, 256],
        ])
        let events = e.apply(.connect([c(0, 0), c(0, 1)]))
        #expect(events.contains(.won))
        #expect(events.contains(.reachedTile(2048)))
        #expect(e.state.hasWon)
    }

    @Test("Undo durumu birebir geri getirir ve tek seviyedir")
    func undo() {
        var e = engine(sample)
        let before = e.state
        e.connect([c(0, 0), c(0, 1)])
        let undone = e.undo()
        #expect(undone)
        #expect(e.state == before)
        let again = e.undo()
        #expect(!again)
    }

    @Test("Undo sonrası aynı bağlantı aynı yeni taşları üretir")
    func undoDoesNotReroll() {
        var e = engine(sample, seed: 42)
        e.connect([c(0, 0), c(0, 1)])
        let first = e.state
        e.undo()
        e.connect([c(0, 0), c(0, 1)])
        #expect(e.state == first)
    }

    @Test("Yeni taş havuzu en yüksek değerle büyür, küçükler daha olasıdır")
    func spawnPool() {
        #expect(ConnectEngine.spawnPool(highest: 64).map(\.value) == [2, 4, 8])
        #expect(ConnectEngine.spawnPool(highest: 1024).map(\.value) == [2, 4, 8, 16, 32])
        let weights = ConnectEngine.spawnPool(highest: 1024).map(\.weight)
        #expect(weights == weights.sorted(by: >))
    }

    @Test("Durum JSON ile birebir geri yüklenir")
    func codable() throws {
        var e = ConnectEngine(seed: 5)
        if let move = ConnectInvariantTests.firstValidPair(in: e.state.grid) { e.connect(move) }
        let data = try JSONEncoder().encode(e.state)
        #expect(try JSONDecoder().decode(ConnectState.self, from: data) == e.state)
    }
}

@Suite("ConnectEngine – değişmezler (rastgele oyunlar)")
struct ConnectInvariantTests {
    /// Tahtadaki ilk geçerli komşu çift.
    static func firstValidPair(in grid: ConnectGrid) -> [Cell]? {
        for (cell, tile) in grid.occupied {
            for neighbor in grid.neighbors(of: cell) where grid[neighbor]?.value == tile.value {
                return [cell, neighbor]
            }
        }
        return nil
    }

    /// Rastgele bir geçerli yol: rastgele başlangıçtan aynı değerli komşulara açgözlü yürüyüş.
    static func randomPath(in grid: ConnectGrid, rng: inout SeededRandom) -> [Cell]? {
        let starts = grid.occupied.map(\.cell).shuffled(using: &rng)
        for start in starts {
            var path = [start]
            let target = Int.random(in: 2...6, using: &rng)
            while path.count < target {
                let options = grid.neighbors(of: path.last!).filter { PathValidator.canExtend(path, with: $0, in: grid) }
                guard let next = options.randomElement(using: &rng) else { break }
                path.append(next)
            }
            if path.count >= 2 { return path }
        }
        return nil
    }

    @Test("500 rastgele oyunda kurallar hiç bozulmaz")
    func randomPlayouts() {
        var rng = SeededRandom(seed: 2248)
        for seed in UInt64(0)..<500 {
            var engine = ConnectEngine(seed: seed)
            var steps = 0
            while !engine.state.isGameOver && steps < 400 {
                guard let path = Self.randomPath(in: engine.state.grid, rng: &rng) else {
                    Issue.record("Oyun bitmemiş ama geçerli yol yok (tohum \(seed))")
                    break
                }
                let before = engine.state
                guard let outcome = engine.connect(path) else {
                    Issue.record("Geçerli yol reddedildi: \(path)")
                    break
                }
                let after = engine.state
                // Tahta her zaman tamamen dolu.
                #expect(after.grid.occupied.count == 25)
                // Taş kimlikleri tekil.
                let ids = after.grid.cells.compactMap { $0?.id }
                #expect(Set(ids).count == ids.count)
                // Tüketilen taşlar tahtadan kalktı, sonuç taşı kaldı.
                #expect(outcome.consumedIDs.allSatisfy { !ids.contains($0) })
                #expect(ids.contains(outcome.resultID))
                // Sonuç bağlantı değerinin iki katı.
                #expect(outcome.resultValue == (before.grid[path[0]]?.value ?? 0) * 2)
                // Skor tutarlı.
                #expect(after.score - before.score == outcome.scoreGained)
                // Oyun sonu bayrağı tahtayla tutarlı.
                #expect(after.isGameOver == !ConnectEngine.hasAvailableMoves(after.grid))
                // Değerler 2'nin kuvveti.
                #expect(after.grid.cells.compactMap { $0?.value }.allSatisfy { $0 >= 2 && $0 & ($0 - 1) == 0 })
                steps += 1
            }
        }
    }
}
