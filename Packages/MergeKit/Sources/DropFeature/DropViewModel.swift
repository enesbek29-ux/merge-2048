import DropEngine
import Foundation
import GameShell
import MergeCore
import Observation
import Persistence

/// Birleşme anında çizilen kısa ömürlü halka efekti.
public struct DropPulse: Identifiable, Equatable, Sendable {
    public let id: Int
    public let x: Double
    public let y: Double
    public let radius: Double
    public let value: Int
    public let chainIndex: Int
    /// Oyun saatine göre doğduğu an.
    public let born: Double
}

/// Drop Mode ekranının durumu ve eylemleri.
///
/// Fizik ve kurallar `DropEngine` içindedir. ViewModel kare saatini yönetir, nişan
/// konumunu tutar, motor olaylarını oturum koordinatörüne iletir ve kaydı planlar.
@MainActor
@Observable
public final class DropViewModel: Identifiable {
    public static let gameID = GameID.drop
    /// Birleşme halkasının ömrü (sn).
    public static let pulseLifetime: Double = 0.45

    public private(set) var bodies: [DropBody] = []
    public private(set) var pulses: [DropPulse] = []
    public private(set) var currentValue = 2
    public private(set) var nextValue = 2
    public private(set) var score = 0
    public private(set) var bestScore = 0
    public private(set) var canUndo = false
    public private(set) var canDrop = true
    public private(set) var isGameOver = false
    public private(set) var showWinOverlay = false
    public private(set) var isNewBest = false
    public private(set) var hasStarted = false
    public private(set) var isPaused = false
    /// Oyun saati (efekt animasyonları bu saate göre çizilir).
    public private(set) var time: Double = 0
    /// 0…1: tehlike çizgisinin üstünde en uzun kalan bloğun süre oranı.
    public private(set) var dangerLevel: Double = 0
    /// Bu bırakmadaki zincir uzunluğu (2 ve üstü ekranda gösterilir).
    public private(set) var chainLength = 0
    public private(set) var chainToken = 0
    public private(set) var lastScoreGain = 0
    public private(set) var scoreGainToken = 0
    /// Nişan alınan yatay konum (dünya birimi). Parmak kalkınca son konum korunur.
    public private(set) var aimX: Double
    /// Parmak şu an tahtada mı?
    public private(set) var isAiming = false

    public var config: DropConfig { engine.state.config }
    public var currentRadius: Double { engine.currentRadius }
    public var isClockRunning: Bool { driver.isRunning }

    private var engine: DropEngine
    private var startedAt: Date
    private var winAcknowledged: Bool
    private var bestAtGameStart: Int
    private var nextPulseID = 0
    private let store: SnapshotStore
    private let session: SessionCoordinator
    private let now: () -> Date
    private let driver = FrameDriver()

    public init(
        store: SnapshotStore,
        records: any RecordStoring,
        observers: [any GameEventObserver] = [],
        engine: DropEngine? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        let session = SessionCoordinator(gameID: Self.gameID, records: records, observers: observers)
        let loadedEngine: DropEngine
        let loadedStart: Date
        let loadedWin: Bool

        if let engine {
            loadedEngine = engine
            loadedStart = now()
            loadedWin = engine.state.hasWon
        } else if case .loaded(let save) = store.load(DropSave.self, for: Self.gameID) {
            loadedEngine = DropEngine(state: save.state, undoState: save.undoState)
            loadedStart = save.startedAt
            loadedWin = save.winAcknowledged
        } else {
            loadedEngine = DropEngine()
            loadedStart = now()
            loadedWin = false
        }

        self.store = store
        self.session = session
        self.now = now
        self.engine = loadedEngine
        self.startedAt = loadedStart
        self.winAcknowledged = loadedWin
        self.bestAtGameStart = session.bestScore
        self.bestScore = max(session.bestScore, loadedEngine.state.score)
        self.aimX = loadedEngine.state.config.width / 2
        syncState()
    }

    public static func hasSavedGame(in store: SnapshotStore) -> Bool {
        store.hasSnapshot(for: gameID)
    }

    /// Fizik ilerliyor mu? (Duraklatma ve sonuç kartları zamanı dondurur.)
    public var isSimulating: Bool {
        !isPaused && !showWinOverlay && !isGameOver
    }

    // MARK: - Saat

    /// Ekran göründüğünde çağrılır: kare saatini başlatır.
    public func startClock() {
        guard !driver.isRunning else { return }
        driver.start { [weak self] dt in
            self?.tick(dt)
        }
    }

    /// Ekran kaybolduğunda çağrılır.
    public func stopClock() {
        driver.stop()
    }

    /// Bir kare: fiziği ilerletir. Testler bunu doğrudan çağırır.
    public func tick(_ deltaTime: Double) {
        guard isSimulating else { return }
        let events = engine.advance(by: deltaTime)
        handle(events, merges: engine.recentMerges)
    }

    // MARK: - Nişan ve bırakma

    /// Parmak tahtada hareket ediyor (dünya biriminde x).
    public func aim(at x: Double) {
        guard isSimulating else { return }
        isAiming = true
        aimX = engine.clampedDropX(x)
    }

    /// Parmak kalktı: blok nişan alınan yerden bırakılır.
    public func release(at x: Double? = nil) {
        isAiming = false
        guard isSimulating else { return }
        if let x { aimX = engine.clampedDropX(x) }
        guard let events = engine.drop(at: aimX) else { return }
        chainLength = 0
        session.handle(events)
        syncState()
        aimX = engine.clampedDropX(aimX)   // yeni bloğun yarıçapı farklı olabilir
        persistSoon()
    }

    /// Sürükleme sistem tarafından iptal edildi.
    public func cancelAim() {
        isAiming = false
    }

    /// VoiceOver: nişanı bir blok genişliği kaydırır.
    public func nudgeAim(by steps: Int) {
        guard isSimulating else { return }
        aimX = engine.clampedDropX(aimX + Double(steps) * currentRadius * 2)
    }

    // MARK: - Eylemler

    public func undo() {
        guard engine.undo() else { return }
        pulses = []
        chainLength = 0
        lastScoreGain = 0
        winAcknowledged = winAcknowledged && engine.state.hasWon
        showWinOverlay = false
        syncState()
        persistSoon()
    }

    public func restart() {
        recordCurrentGameIfPlayed()
        engine.restart()
        startedAt = now()
        winAcknowledged = false
        showWinOverlay = false
        isPaused = false
        pulses = []
        chainLength = 0
        lastScoreGain = 0
        aimX = config.width / 2
        bestAtGameStart = session.bestScore
        bestScore = session.bestScore
        syncState()
        session.saveNow { persist() }
    }

    public func keepPlaying() {
        winAcknowledged = true
        showWinOverlay = false
        persistSoon()
    }

    public func pause() {
        guard !isGameOver, !showWinOverlay else { return }
        isAiming = false
        isPaused = true
    }

    public func resume() {
        isPaused = false
    }

    public func saveNow() {
        session.saveNow { persist() }
    }

    public func enterBackground() {
        isAiming = false
        if hasStarted { pause() }
        saveNow()
    }

    public var boardAccessibilityDescription: String {
        let values = bodies.map(\.value).sorted(by: >)
        guard !values.isEmpty else { return "" }
        return values.prefix(12).map(String.init).joined(separator: ", ")
    }

    // MARK: - İç işler

    private func handle(_ events: [GameEvent], merges: [DropMerge]) {
        if !events.isEmpty { session.handle(events) }

        for merge in merges {
            nextPulseID += 1
            pulses.append(DropPulse(
                id: nextPulseID, x: merge.x, y: merge.y, radius: config.radius(for: merge.value),
                value: merge.value, chainIndex: merge.chainIndex, born: engine.state.time
            ))
            lastScoreGain = merge.points
            scoreGainToken += 1
            if merge.chainIndex >= 2 {
                chainLength = merge.chainIndex
                chainToken += 1
            }
        }
        let t = engine.state.time
        if pulses.contains(where: { t - $0.born > Self.pulseLifetime }) {
            pulses.removeAll { t - $0.born > Self.pulseLifetime }
        }

        if events.contains(.won), !winAcknowledged {
            showWinOverlay = true
        }
        syncState()
        if !merges.isEmpty || events.contains(.gameOver) {
            persistSoon()
        }
    }

    private func syncState() {
        let state = engine.state
        bodies = state.bodies
        time = state.time
        currentValue = state.currentValue
        nextValue = state.nextValue
        score = state.score
        bestScore = max(bestScore, session.bestScore, state.score)
        isNewBest = state.score > bestAtGameStart && state.score >= bestScore && state.score > 0
        canUndo = engine.canUndo
        canDrop = engine.canDrop
        isGameOver = state.isGameOver
        hasStarted = state.moveCount > 0
        let worst = state.bodies.map(\.dangerTime).max() ?? 0
        dangerLevel = min(1, worst / state.config.dangerLimit)
        if isGameOver {
            isPaused = false
            isAiming = false
        }
    }

    private func recordCurrentGameIfPlayed() {
        let state = engine.state
        guard state.moveCount > 0 else { return }
        session.finish(GameSummary(
            gameID: Self.gameID,
            startedAt: startedAt,
            endedAt: now(),
            score: state.score,
            highestTile: state.highestTile,
            mergeCount: state.mergeCount,
            moveCount: state.moveCount,
            longestChain: state.longestChain,
            won: state.hasWon
        ))
    }

    private func persistSoon() {
        session.scheduleSave { [weak self] in self?.persist() }
    }

    private func persist() {
        let save = DropSave(
            state: engine.state,
            undoState: engine.undoState,
            startedAt: startedAt,
            winAcknowledged: winAcknowledged
        )
        do {
            try store.save(save, for: Self.gameID)
        } catch {
            assertionFailure("Drop kaydı yazılamadı: \(error)")
        }
    }
}
