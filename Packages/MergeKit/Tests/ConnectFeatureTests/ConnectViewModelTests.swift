import ConnectEngine
@testable import ConnectFeature
import Foundation
import MergeCore
import Persistence
import Testing

@Suite("ConnectViewModel – sürükleme ve oyun akışı")
@MainActor
struct ConnectViewModelTests {
    private func c(_ r: Int, _ k: Int) -> Cell { Cell(row: r, column: k) }

    private func makeStore() -> SnapshotStore {
        SnapshotStore(rootDirectory: FileManager.default.temporaryDirectory
            .appendingPathComponent("ConnectVM-\(UUID().uuidString)", isDirectory: true))
    }

    private let sample: [[Int]] = [
        [2, 2, 4, 8, 8],
        [2, 4, 4, 8, 16],
        [4, 2, 2, 16, 16],
        [8, 8, 2, 32, 2],
        [16, 4, 4, 2, 2],
    ]

    private func model(records: InMemoryRecordStore = InMemoryRecordStore(), store: SnapshotStore? = nil) -> ConnectViewModel {
        ConnectViewModel(
            store: store ?? makeStore(),
            records: records,
            engine: ConnectEngine(state: ConnectState(grid: ConnectGrid(values: sample), rng: SeededRandom(seed: 1)))
        )
    }

    @Test("Sürükleme aynı değerli komşuları sırayla seçer")
    func selection() {
        let m = model()
        m.dragEntered(c(0, 0))
        m.dragEntered(c(0, 1))
        m.dragEntered(c(1, 0))   // çapraz
        #expect(m.selection == [c(0, 0), c(0, 1), c(1, 0)])
        #expect(m.previewResult == 4)
        #expect(m.previewPoints == 6)
    }

    @Test("Farklı değerli veya komşu olmayan hücre seçime eklenmez")
    func rejectsInvalidCells() {
        let m = model()
        m.dragEntered(c(0, 0))
        m.dragEntered(c(1, 1))   // 4: farklı değer
        m.dragEntered(c(2, 2))   // komşu değil
        #expect(m.selection == [c(0, 0)])
    }

    @Test("Bir önceki hücreye dönmek son seçimi bırakır")
    func backtrack() {
        let m = model()
        m.dragEntered(c(0, 0))
        m.dragEntered(c(0, 1))
        m.dragEntered(c(0, 0))
        #expect(m.selection == [c(0, 0)])
    }

    @Test("Seçili bir taş ikinci kez seçilemez")
    func noRepeat() {
        let m = model()
        m.dragEntered(c(0, 0))
        m.dragEntered(c(0, 1))
        m.dragEntered(c(1, 0))
        m.dragEntered(c(0, 0))   // zaten seçili, bir önceki değil
        #expect(m.selection == [c(0, 0), c(0, 1), c(1, 0)])
    }

    @Test("Parmak kalkınca bağlantı uygulanır, skor ve best güncellenir")
    func releaseApplies() {
        let records = InMemoryRecordStore()
        let m = model(records: records)
        m.dragEntered(c(4, 3))
        m.dragEntered(c(4, 4))
        m.dragEnded()
        #expect(m.selection.isEmpty)
        #expect(m.score == 4)
        #expect(records.summary(for: .connect).bestScore == 4)
        #expect(records.summary(for: .classic).bestScore == 0, "Classic best skoru etkilenmemeli")
        #expect(m.canUndo)
    }

    @Test("Tek taşta bırakmak hiçbir şey yapmaz")
    func singleTapCancels() {
        let m = model()
        m.dragEntered(c(0, 0))
        m.dragEnded()
        #expect(m.score == 0)
        #expect(!m.canUndo)
        #expect(m.rejectToken == 0)
    }

    @Test("Duraklatılmışken seçim yapılamaz")
    func pausedIgnoresDrag() {
        let m = model()
        m.pause()
        m.dragEntered(c(0, 0))
        #expect(m.selection.isEmpty)
    }

    @Test("Kayıt ve yeniden yükleme")
    func resume() {
        let store = makeStore()
        let records = InMemoryRecordStore()
        let first = model(records: records, store: store)
        first.dragEntered(c(0, 0)); first.dragEntered(c(0, 1)); first.dragEnded()
        first.saveNow()
        let second = ConnectViewModel(store: store, records: records)
        #expect(second.score == first.score)
        #expect(second.canUndo)
        #expect(second.tiles.count == 25)
    }

    @Test("Undo bağlantıyı geri alır")
    func undo() {
        let m = model()
        m.dragEntered(c(0, 0)); m.dragEntered(c(0, 1)); m.dragEnded()
        m.undo()
        #expect(m.score == 0)
        #expect(m.tiles.count == 25)
        #expect(!m.canUndo)
    }

    @Test("Restart oynanmış oyunu en uzun zincirle kaydeder")
    func restartRecords() {
        let records = InMemoryRecordStore()
        let m = model(records: records)
        m.dragEntered(c(0, 0)); m.dragEntered(c(0, 1)); m.dragEntered(c(1, 0)); m.dragEnded()
        m.restart()
        #expect(records.games.count == 1)
        #expect(records.games.first?.longestChain == 3)
        #expect(records.games.first?.gameID == .connect)
    }
}

@Suite("BoardGeometry – dokunma alanı")
struct BoardGeometryTests {
    let geometry = BoardGeometry(count: 5, side: 340, spacing: 10)

    @Test("Hücre merkezi o hücreye denk gelir")
    func centers() {
        for row in 0..<5 {
            for column in 0..<5 {
                let cell = Cell(row: row, column: column)
                #expect(geometry.cell(at: geometry.center(of: cell)) == cell)
            }
        }
    }

    @Test("Hücre köşesi ve aralar hiçbir hücreye sayılmaz")
    func corners() {
        let a = geometry.center(of: Cell(row: 0, column: 0))
        let b = geometry.center(of: Cell(row: 1, column: 1))
        let middle = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
        #expect(geometry.cell(at: middle) == nil)
        #expect(geometry.cell(at: CGPoint(x: -5, y: -5)) == nil)
    }

    @Test("Hızlı çapraz sürükleme köşedeki yan hücreleri seçmez")
    func diagonalSweep() {
        let start = geometry.center(of: Cell(row: 0, column: 0))
        let end = geometry.center(of: Cell(row: 2, column: 2))
        #expect(geometry.cells(from: start, to: end) == [Cell(row: 0, column: 0), Cell(row: 1, column: 1), Cell(row: 2, column: 2)])
    }

    @Test("Hızlı yatay sürükleme aradaki hücreleri atlamaz")
    func horizontalSweep() {
        let start = geometry.center(of: Cell(row: 3, column: 0))
        let end = geometry.center(of: Cell(row: 3, column: 4))
        #expect(geometry.cells(from: start, to: end) == (0..<5).map { Cell(row: 3, column: $0) })
    }
}
