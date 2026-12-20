@testable import ClassicEngine
import Foundation
import MergeCore
import Testing

@Suite("ClassicEngine – kurallar")
struct ClassicEngineTests {
    private func engine(_ values: [[Int]], seed: UInt64 = 1, hasWon: Bool = false) -> ClassicEngine {
        ClassicEngine(state: ClassicState(board: Board(values: values), hasWon: hasWon, rng: SeededRandom(seed: seed)))
    }

    @Test("Yeni oyun iki taşla başlar, taşlar 2 veya 4'tür")
    func newGame() {
        for seed in UInt64(0)..<200 {
            let engine = ClassicEngine(seed: seed)
            let tiles = engine.state.board.occupied
            #expect(tiles.count == 2)
            #expect(tiles.allSatisfy { [2, 4].contains($0.tile.value) })
            #expect(engine.state.score == 0)
            #expect(!engine.canUndo)
        }
    }

    @Test("Aynı tohum aynı oyunu üretir")
    func deterministic() {
        var a = ClassicEngine(seed: 99)
        var b = ClassicEngine(seed: 99)
        for direction in [Direction.left, .up, .right, .down, .left, .left, .up] {
            _ = a.move(direction)
            _ = b.move(direction)
        }
        #expect(a.state == b.state)
    }

    @Test("Dört yönde kaydırma")
    func fourDirections() {
        let start: [[Int]] = [
            [2, 0, 0, 2],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [2, 0, 0, 0],
        ]
        var left = engine(start); left.move(.left)
        #expect(left.state.board[Position(row: 0, column: 0)]?.value == 4)

        var right = engine(start); right.move(.right)
        #expect(right.state.board[Position(row: 0, column: 3)]?.value == 4)
        #expect(right.state.board[Position(row: 3, column: 3)]?.value == 2)

        var up = engine(start); up.move(.up)
        #expect(up.state.board[Position(row: 0, column: 0)]?.value == 4)
        #expect(up.state.board[Position(row: 0, column: 3)]?.value == 2)

        var down = engine(start); down.move(.down)
        #expect(down.state.board[Position(row: 3, column: 0)]?.value == 4)
        #expect(down.state.board[Position(row: 3, column: 3)]?.value == 2)
    }

    @Test("Geçerli hamleden sonra tam bir yeni taş eklenir")
    func spawnAfterMove() {
        var e = engine([
            [2, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ])
        let outcome = e.move(.right)
        #expect(outcome?.spawned != nil)
        #expect(e.state.board.occupied.count == 2)
        #expect(e.state.moveCount == 1)
    }

    @Test("Hareket olmayan kaydırma durumu değiştirmez, yeni taş eklemez")
    func noOpMove() {
        var e = engine([
            [2, 4, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ])
        let before = e.state
        let left = e.move(.left)
        let up = e.move(.up)
        let events = e.apply(.swipe(.up))
        #expect(left == nil)
        #expect(up == nil)
        #expect(events.isEmpty)
        #expect(e.state == before)
        #expect(!e.canUndo)
    }

    @Test("Skor birleşen taşın yeni değeri kadar artar")
    func scoring() {
        var e = engine([
            [2, 2, 4, 4],
            [8, 8, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ])
        let events = e.apply(.swipe(.left))
        #expect(e.state.score == 4 + 8 + 16)
        #expect(e.state.mergeCount == 3)
        #expect(events.contains(.scoreChanged(total: 28, delta: 28)))
        #expect(events.filter { if case .merged = $0 { true } else { false } }.count == 3)
    }

    @Test("Bir taş aynı hamlede ikinci kez birleşmez (tahta düzeyinde)")
    func noDoubleMerge() {
        var e = engine([
            [4, 4, 8, 0],
            [2, 2, 2, 2],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ])
        e.move(.left)
        #expect(Array(e.state.board.values[0].prefix(2)) == [8, 8])
        #expect(Array(e.state.board.values[1].prefix(2)) == [4, 4])
    }

    @Test("Yeni taşın 2 olma olasılığı 4'ten yüksektir (~%90)")
    func spawnDistribution() {
        var twos = 0, fours = 0
        for seed in UInt64(0)..<5_000 {
            let engine = ClassicEngine(seed: seed)
            for (_, tile) in engine.state.board.occupied {
                if tile.value == 2 { twos += 1 } else { fours += 1 }
            }
        }
        let ratio = Double(twos) / Double(twos + fours)
        #expect(ratio > 0.87 && ratio < 0.93, "2 oranı: \(ratio)")
    }

    @Test("2048'e ulaşınca bir kez 'won' olayı gelir ve oyun devam eder")
    func winOnceAndContinue() {
        var e = engine([
            [1024, 1024, 0, 0],
            [2, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ])
        let events = e.apply(.swipe(.left))
        #expect(events.contains(.won))
        #expect(events.contains(.reachedTile(2048)))
        #expect(e.state.hasWon)
        #expect(!e.state.isGameOver)

        let more = e.apply(.swipe(.right))
        #expect(!more.isEmpty, "2048 sonrası oynamaya devam edilebilmeli")
        #expect(!more.contains(.won))
    }

    @Test("Geçerli hamle kalmayınca oyun biter")
    func gameOver() {
        // Tek boş hücre: sağa kaydırınca dolar ve hiçbir komşu eşleşmez.
        var e = engine([
            [2, 4, 2, 0],
            [4, 2, 4, 2],
            [2, 4, 2, 4],
            [4, 2, 4, 2],
        ], seed: 3)
        let events = e.apply(.swipe(.right))
        // Yeni taş (0,0)'a gelir; 2 veya 4 olabilir. 4 gelirse (0,1)=2 ile komşu değil;
        // 2 gelirse (0,1)=2 ile eşleşir. Sonucu tahtaya göre doğrula.
        #expect(e.state.isGameOver == !ClassicEngine.hasAvailableMoves(e.state.board))
        #expect(events.contains(.gameOver) == e.state.isGameOver)
    }

    @Test("Dolu ve eşleşmesiz tahtada hamle yoktur")
    func noAvailableMoves() {
        let full = Board(values: [
            [2, 4, 2, 4],
            [4, 2, 4, 2],
            [2, 4, 2, 4],
            [4, 2, 4, 2],
        ])
        #expect(!ClassicEngine.hasAvailableMoves(full))
        let mergeable = Board(values: [
            [2, 4, 2, 4],
            [4, 2, 4, 2],
            [2, 4, 2, 4],
            [4, 2, 4, 4],
        ])
        #expect(ClassicEngine.hasAvailableMoves(mergeable))
    }

    @Test("Oyun bittikten sonra hamle kabul edilmez")
    func noMovesAfterGameOver() {
        var state = ClassicState(board: Board(values: [
            [2, 4, 2, 4],
            [4, 2, 4, 2],
            [2, 4, 2, 4],
            [4, 2, 4, 2],
        ]), rng: SeededRandom(seed: 1))
        state.isGameOver = true
        var e = ClassicEngine(state: state)
        let events = e.apply(.swipe(.left))
        #expect(events.isEmpty)
    }

    @Test("Undo durumu ve skoru birebir geri getirir, tek seviyedir")
    func undo() {
        var e = engine([
            [2, 2, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ])
        let before = e.state
        e.move(.left)
        #expect(e.canUndo)
        let undone = e.undo()
        #expect(undone)
        #expect(e.state == before)
        #expect(!e.canUndo)
        let undoneAgain = e.undo()
        #expect(!undoneAgain)
    }

    @Test("Undo sonrası aynı hamle aynı yeni taşı üretir (yeniden zarlama yok)")
    func undoDoesNotReroll() {
        var e = ClassicEngine(seed: 123)
        let direction = Direction.allCases.first { var copy = e; return copy.move($0) != nil }!
        e.move(direction)
        let firstResult = e.state
        e.undo()
        e.move(direction)
        #expect(e.state == firstResult)
    }

    @Test("Restart yeni oyun başlatır ve Undo geçmişini siler")
    func restart() {
        var e = ClassicEngine(seed: 5)
        for d in Direction.allCases { e.move(d) }
        e.restart()
        #expect(e.state.score == 0)
        #expect(e.state.board.occupied.count == 2)
        #expect(!e.canUndo)
    }

    @Test("Hamle ayrıntısı animasyon için doğru konumları verir")
    func outcomeDetails() {
        var e = engine([
            [0, 2, 0, 2],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ])
        let outcome = e.move(.left)!
        #expect(outcome.merges == [.init(survivorID: 1, consumedID: 2, at: Position(row: 0, column: 0), value: 4)])
        #expect(outcome.moves.contains(.init(tileID: 1, from: Position(row: 0, column: 1), to: Position(row: 0, column: 0))))
        #expect(outcome.moves.contains(.init(tileID: 2, from: Position(row: 0, column: 3), to: Position(row: 0, column: 0))))
        #expect(e.state.board.cells.compactMap { $0?.id }.contains(2) == false)
    }

    @Test("Durum JSON ile kaydedilip birebir geri yüklenir")
    func codable() throws {
        var e = ClassicEngine(seed: 77)
        for d in [Direction.left, .down, .right] { e.move(d) }
        let data = try JSONEncoder().encode(e.state)
        let restored = try JSONDecoder().decode(ClassicState.self, from: data)
        #expect(restored == e.state)
    }
}

@Suite("ClassicEngine – değişmezler (rastgele oyunlar)")
struct ClassicInvariantTests {
    @Test("1.000 rastgele oyunda kurallar hiç bozulmaz")
    func randomPlayouts() {
        var picker = SeededRandom(seed: 2_048)
        for seed in UInt64(0)..<1_000 {
            var engine = ClassicEngine(seed: seed)
            var steps = 0
            while !engine.state.isGameOver && steps < 2_000 {
                let before = engine.state
                let direction = Direction.allCases.randomElement(using: &picker)!
                let sumBefore = before.board.cells.compactMap { $0?.value }.reduce(0, +)
                let ids = before.board.cells.compactMap { $0?.id }

                guard let outcome = engine.move(direction) else {
                    #expect(engine.state == before)
                    steps += 1
                    continue
                }

                let after = engine.state
                let sumAfter = after.board.cells.compactMap { $0?.value }.reduce(0, +)
                let spawned = outcome.spawned?.tile.value ?? 0

                // Taş toplamı korunur: yeni toplam = eski toplam + yeni taş.
                #expect(sumAfter == sumBefore + spawned)
                // Skor yalnızca birleşmelerle artar.
                #expect(after.score - before.score == outcome.scoreGained)
                // Bir taş bir hamlede en fazla bir birleşmeye girer.
                let involved = outcome.merges.flatMap { [$0.survivorID, $0.consumedID] }
                #expect(Set(involved).count == involved.count)
                // Taş kimlikleri tekildir.
                let afterIDs = after.board.cells.compactMap { $0?.id }
                #expect(Set(afterIDs).count == afterIDs.count)
                // Tüketilen taşlar tahtadan kalkar.
                #expect(outcome.merges.allSatisfy { !afterIDs.contains($0.consumedID) && ids.contains($0.consumedID) })
                // Oyun sonu bayrağı tahtayla tutarlıdır.
                #expect(after.isGameOver == !ClassicEngine.hasAvailableMoves(after.board))
                // Değerler 2'nin kuvvetidir.
                #expect(after.board.cells.compactMap { $0?.value }.allSatisfy { $0 >= 2 && $0 & ($0 - 1) == 0 })
                steps += 1
            }
        }
    }
}
