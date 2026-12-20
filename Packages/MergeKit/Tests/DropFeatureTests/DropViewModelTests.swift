import DropEngine
@testable import DropFeature
import Foundation
import MergeCore
import Persistence
import Testing

@Suite("DropViewModel – nişan, bırakma ve oyun akışı")
@MainActor
struct DropViewModelTests {
    private func makeStore() -> SnapshotStore {
        SnapshotStore(rootDirectory: FileManager.default.temporaryDirectory
            .appendingPathComponent("DropVM-\(UUID().uuidString)", isDirectory: true))
    }

    private func model(
        records: InMemoryRecordStore = InMemoryRecordStore(),
        store: SnapshotStore? = nil,
        engine: DropEngine = DropEngine(seed: 5)
    ) -> DropViewModel {
        DropViewModel(store: store ?? makeStore(), records: records, engine: engine)
    }

    /// İki eş blok yan yana zeminde: ilk karede birleşirler.
    private func mergingEngine(value: Int) -> DropEngine {
        let config = DropConfig.standard
        let r = config.radius(for: value)
        var state = DropState(config: config, rng: SeededRandom(seed: 1))
        for (index, x) in [2.0, 2.0 + 2 * r].enumerated() {
            state.bodies.append(DropBody(id: index + 1, value: value, x: x, y: config.height - r, radius: r))
        }
        state.nextBodyID = 3
        state.highestTile = value
        state.moveCount = 1
        return DropEngine(state: state)
    }

    private func frames(_ m: DropViewModel, seconds: Double) {
        var t = 0.0
        while t < seconds {
            m.tick(1.0 / 60.0)
            t += 1.0 / 60.0
        }
    }

    @Test("Yeni oyun ortadan nişan alır, tahta boştur")
    func initialState() {
        let m = model()
        #expect(m.bodies.isEmpty)
        #expect(m.aimX == m.config.width / 2)
        #expect(m.canDrop)
        #expect(!m.hasStarted)
        #expect(!m.canUndo)
    }

    @Test("Nişan alanın içine sıkıştırılır; bırakınca blok o konumdan düşer")
    func aimAndRelease() {
        let m = model()
        let value = m.currentValue
        let next = m.nextValue
        m.aim(at: -3)
        #expect(m.aimX == m.currentRadius)
        #expect(m.isAiming)
        m.release(at: 6)
        #expect(!m.isAiming)
        #expect(m.bodies.count == 1)
        #expect(m.bodies[0].value == value)
        #expect(m.bodies[0].x == 6)
        #expect(m.currentValue == next)
        #expect(m.hasStarted)
        #expect(m.canUndo)
        #expect(!m.canDrop)
    }

    @Test("Bekleme süresi dolmadan ikinci bırakma yok sayılır")
    func cooldown() {
        let m = model()
        m.release(at: 3)
        m.release(at: 5)
        #expect(m.bodies.count == 1)
        frames(m, seconds: 0.5)
        #expect(m.canDrop)
        m.release(at: 5)
        #expect(m.bodies.count == 2)
    }

    @Test("Kareler fiziği ilerletir; duraklatınca zaman durur")
    func tickAndPause() {
        let m = model()
        m.release(at: 4.5)
        let y0 = m.bodies[0].y
        frames(m, seconds: 0.3)
        #expect(m.bodies[0].y > y0)
        m.pause()
        #expect(m.isPaused)
        let frozen = m.bodies
        let t = m.time
        frames(m, seconds: 0.5)
        #expect(m.bodies == frozen)
        #expect(m.time == t)
        m.release(at: 2)   // duraklatılmışken bırakılamaz
        #expect(m.bodies.count == 1)
        m.resume()
        frames(m, seconds: 0.1)
        #expect(m.time > t)
    }

    @Test("Birleşme puan, halka efekti ve best skor üretir")
    func mergeEffects() {
        let records = InMemoryRecordStore()
        let m = model(records: records, engine: mergingEngine(value: 8))
        m.tick(1.0 / 60.0)
        #expect(m.score == 16)
        #expect(m.lastScoreGain == 16)
        #expect(m.pulses.count == 1)
        #expect(m.bestScore == 16)
        #expect(records.summary(for: .drop).bestScore == 16)
        frames(m, seconds: DropViewModel.pulseLifetime + 0.1)
        #expect(m.pulses.isEmpty)
    }

    @Test("2048'e ulaşınca kazanma kartı açılır; devam edilebilir")
    func winOverlay() {
        let m = model(engine: mergingEngine(value: 1024))
        m.tick(1.0 / 60.0)
        #expect(m.showWinOverlay)
        #expect(!m.isSimulating)
        m.keepPlaying()
        #expect(!m.showWinOverlay)
        #expect(m.isSimulating)
    }

    @Test("Undo son bırakmayı geri alır")
    func undo() {
        let m = model()
        let value = m.currentValue
        m.release(at: 3)
        frames(m, seconds: 0.4)
        m.undo()
        #expect(m.bodies.isEmpty)
        #expect(m.currentValue == value)
        #expect(!m.canUndo)
    }

    @Test("Yeniden başlatma oynanmış oyunu kayda geçirir")
    func restartRecords() {
        let records = InMemoryRecordStore()
        let m = model(records: records)
        m.release(at: 3)
        frames(m, seconds: 0.5)
        m.restart()
        #expect(records.games.count == 1)
        #expect(records.games[0].gameID == .drop)
        #expect(m.bodies.isEmpty)
        #expect(m.score == 0)
        // Hiç oynanmamış oyun kayda geçmez.
        m.restart()
        #expect(records.games.count == 1)
    }

    @Test("Kayıt diske yazılır ve yeni ekran aynı durumdan açılır")
    func persistence() {
        let store = makeStore()
        let m = model(store: store)
        m.release(at: 3)
        frames(m, seconds: 0.3)
        m.saveNow()
        #expect(DropViewModel.hasSavedGame(in: store))

        let reopened = DropViewModel(store: store, records: InMemoryRecordStore())
        #expect(reopened.bodies == m.bodies)
        #expect(reopened.time == m.time)
        #expect(reopened.canUndo)
    }

    @Test("Arka plana geçince oyun duraklar ve kaydedilir")
    func background() {
        let store = makeStore()
        let m = model(store: store)
        m.release(at: 3)
        m.enterBackground()
        #expect(m.isPaused)
        #expect(DropViewModel.hasSavedGame(in: store))
    }

    @Test("VoiceOver nişanı blok genişliği kadar kaydırır")
    func nudge() {
        let m = model()
        let start = m.aimX
        m.nudgeAim(by: 1)
        #expect(abs(m.aimX - (start + m.currentRadius * 2)) < 1e-9)
        m.nudgeAim(by: -100)
        #expect(m.aimX == m.currentRadius)
    }

    @Test("Ekran ölçeği en-boy oranını korur ve dokunuşu dünya birimine çevirir")
    func geometry() {
        let g = DropGeometry(config: .standard, fitting: CGSize(width: 360, height: 1000))
        #expect(g.scale == 40)
        #expect(g.size == CGSize(width: 360, height: 640))
        #expect(g.worldX(fromScreen: 180) == 4.5)
        #expect(g.worldX(fromScreen: -20) == 0)
        #expect(g.worldX(fromScreen: 999) == 9)
        let tall = DropGeometry(config: .standard, fitting: CGSize(width: 1000, height: 320))
        #expect(tall.scale == 20)
        #expect(tall.point(x: 9, y: 16) == CGPoint(x: 180, y: 320))
    }
}
