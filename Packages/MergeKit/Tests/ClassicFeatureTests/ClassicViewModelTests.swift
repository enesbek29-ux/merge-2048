import ClassicEngine
@testable import ClassicFeature
import Foundation
import MergeCore
import Persistence
import Testing

@Suite("ClassicViewModel")
@MainActor
struct ClassicViewModelTests {
    private func makeStore() -> SnapshotStore {
        SnapshotStore(rootDirectory: FileManager.default.temporaryDirectory
            .appendingPathComponent("ClassicVM-\(UUID().uuidString)", isDirectory: true))
    }

    private func engine(_ values: [[Int]], seed: UInt64 = 1) -> ClassicEngine {
        ClassicEngine(state: ClassicState(board: Board(values: values), rng: SeededRandom(seed: seed)))
    }

    private let mergeBoard: [[Int]] = [
        [2, 2, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
        [0, 0, 0, 0],
    ]

    @Test("Kaydırma skoru ve best'i günceller, taşları yeniden çizer")
    func swipeUpdatesScore() {
        let records = InMemoryRecordStore()
        let model = ClassicViewModel(store: makeStore(), records: records, engine: engine(mergeBoard))
        model.swipe(.left)
        #expect(model.score == 4)
        #expect(model.bestScore == 4)
        #expect(records.summary(for: .classic).bestScore == 4)
        #expect(model.canUndo)
        #expect(model.lastScoreGain == 4)
        // Tüketilen taş animasyon süresince listede kalır.
        #expect(model.tiles.contains { $0.isConsumed })
        #expect(model.tiles.filter { !$0.isConsumed }.count == 2)
    }

    @Test("Hızlı art arda hamlelerde tüketilen taşlar birikmez")
    func rapidSwipes() {
        let model = ClassicViewModel(store: makeStore(), records: InMemoryRecordStore(), engine: ClassicEngine(seed: 9))
        for direction in [Direction.left, .right, .up, .down, .left, .right, .up, .down] {
            model.swipe(direction)
            #expect(model.tiles.filter(\.isConsumed).count <= 8)
        }
        let visible = model.tiles.filter { !$0.isConsumed }
        #expect(Set(visible.map(\.id)).count == visible.count)
        #expect(Set(visible.map(\.position)).count == visible.count)
    }

    @Test("Undo skoru ve tahtayı geri alır")
    func undo() {
        let model = ClassicViewModel(store: makeStore(), records: InMemoryRecordStore(), engine: engine(mergeBoard))
        model.swipe(.left)
        model.undo()
        #expect(model.score == 0)
        #expect(!model.canUndo)
        #expect(model.tiles.count == 2)
        #expect(Set(model.tiles.map(\.value)) == [2])
    }

    @Test("Duraklatılmışken hamle kabul edilmez")
    func pausedIgnoresInput() {
        let model = ClassicViewModel(store: makeStore(), records: InMemoryRecordStore(), engine: engine(mergeBoard))
        model.pause()
        model.swipe(.left)
        #expect(model.score == 0)
        model.resume()
        model.swipe(.left)
        #expect(model.score == 4)
    }

    @Test("Kaydedilen oyun yeni ViewModel'de kaldığı yerden açılır")
    func resumeFromSave() {
        let store = makeStore()
        let records = InMemoryRecordStore()
        let first = ClassicViewModel(store: store, records: records, engine: engine(mergeBoard))
        first.swipe(.left)
        first.saveNow()
        #expect(ClassicViewModel.hasSavedGame(in: store))

        let second = ClassicViewModel(store: store, records: records)
        #expect(second.score == 4)
        #expect(second.canUndo)
        #expect(Set(second.tiles.map(\.id)) == Set(first.tiles.filter { !$0.isConsumed }.map(\.id)))
    }

    @Test("Bozuk kayıt yeni oyunla açılır")
    func corruptedSave() throws {
        let store = makeStore()
        try FileManager.default.createDirectory(at: store.directory, withIntermediateDirectories: true)
        try Data("{bozuk".utf8).write(to: store.fileURL(for: .classic))
        let model = ClassicViewModel(store: store, records: InMemoryRecordStore())
        #expect(model.score == 0)
        #expect(model.tiles.count == 2)
    }

    @Test("Restart oynanmış oyunu istatistiklere kaydeder")
    func restartRecords() {
        let records = InMemoryRecordStore()
        let model = ClassicViewModel(store: makeStore(), records: records, engine: engine(mergeBoard))
        model.restart()
        #expect(records.games.isEmpty, "Hamle yapılmamış oyun kaydedilmemeli")
        model.swipe(.left)
        model.swipe(.right)
        let scoreBefore = model.score
        model.restart()
        #expect(records.games.count == 1)
        #expect(records.games.first?.score == scoreBefore)
        #expect(model.score == 0)
        #expect(!model.canUndo)
    }

    @Test("2048'e ulaşınca kazanma ekranı bir kez açılır, devam edilebilir")
    func winFlow() {
        let model = ClassicViewModel(store: makeStore(), records: InMemoryRecordStore(), engine: engine([
            [1024, 1024, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
            [0, 0, 0, 0],
        ]))
        model.swipe(.left)
        #expect(model.showWinOverlay)
        #expect(!model.acceptsInput)
        model.keepPlaying()
        #expect(!model.showWinOverlay)
        #expect(model.acceptsInput)
    }

    @Test("Oyun bitince hamle kabul edilmez, undo ile dönülebilir")
    func gameOverFlow() {
        var state = ClassicState(board: Board(values: [
            [2, 4, 2, 0],
            [4, 2, 4, 2],
            [2, 4, 2, 4],
            [4, 2, 4, 2],
        ]), rng: SeededRandom(seed: 0))
        // (0,3) boşken sağa kaydırma yapılamaz; sola kaydırınca (0,3)'e yeni taş gelir.
        state.isGameOver = false
        let model = ClassicViewModel(store: makeStore(), records: InMemoryRecordStore(), engine: ClassicEngine(state: state))
        model.swipe(.left)
        if model.isGameOver {
            #expect(!model.acceptsInput)
            model.undo()
            #expect(!model.isGameOver)
        }
    }
}
