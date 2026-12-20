import ConnectEngine
import Foundation
import GameShell
import MergeCore
import Observation
import Persistence

/// Ekranda çizilen tek bir Connect taşı.
public struct ConnectTileItem: Identifiable, Equatable, Sendable {
    public let id: Int
    public var value: Int
    public var cell: Cell
    /// Bağlantıda tüketilen taş: sonuç hücresine kayar, sonra kaldırılır.
    public var isConsumed: Bool = false
    public var mergePulse: Int = 0
    /// Bu hamlede üstten gelen yeni taş ve kaç hücre yukarıdan düştüğü.
    public var isNew: Bool = false
    public var dropRows: Int = 0
}

/// Connect 2248 ekranının durumu ve eylemleri.
///
/// Sürükleme mantığı (seçim, geri gitme, tekrar seçimi engelleme) burada; bağlantı
/// kuralları ve birleşme `ConnectEngine` içindedir. Parmak kalkınca bağlantı motora verilir.
@MainActor
@Observable
public final class ConnectViewModel: Identifiable {
    public static let gameID = GameID.connect
    /// Tüketilen taşların sonuç hücresine kayma süresi.
    public static let collapseDuration: Double = 0.18

    public private(set) var tiles: [ConnectTileItem] = []
    /// Şu an parmakla seçili hücreler, seçim sırasıyla.
    public private(set) var selection: [Cell] = []
    public private(set) var score = 0
    public private(set) var bestScore = 0
    public private(set) var canUndo = false
    public private(set) var isGameOver = false
    public private(set) var showWinOverlay = false
    public private(set) var isNewBest = false
    public private(set) var hasStarted = false
    public private(set) var isPaused = false
    public private(set) var lastScoreGain = 0
    public private(set) var scoreGainToken = 0
    /// Geçersiz bırakmada artar (tahta "sallanma" animasyonu).
    public private(set) var rejectToken = 0

    public var boardSize: Int { engine.state.grid.size }

    private var engine: ConnectEngine
    private var startedAt: Date
    private var winAcknowledged: Bool
    private var bestAtGameStart: Int
    private let store: SnapshotStore
    private let session: SessionCoordinator
    private let now: () -> Date
    private var cleanupTask: Task<Void, Never>?

    public init(
        store: SnapshotStore,
        records: any RecordStoring,
        observers: [any GameEventObserver] = [],
        engine: ConnectEngine? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        let session = SessionCoordinator(gameID: Self.gameID, records: records, observers: observers)
        let loadedEngine: ConnectEngine
        let loadedStart: Date
        let loadedWin: Bool

        if let engine {
            loadedEngine = engine
            loadedStart = now()
            loadedWin = engine.state.hasWon
        } else if case .loaded(let save) = store.load(ConnectSave.self, for: Self.gameID) {
            loadedEngine = ConnectEngine(state: save.state, undoState: save.undoState)
            loadedStart = save.startedAt
            loadedWin = save.winAcknowledged
        } else {
            loadedEngine = ConnectEngine()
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
        rebuildTiles()
        syncFlags()
    }

    public static func hasSavedGame(in store: SnapshotStore) -> Bool {
        store.hasSnapshot(for: gameID)
    }

    public var acceptsInput: Bool {
        !isPaused && !showWinOverlay && !isGameOver
    }

    // MARK: - Seçim bilgisi

    /// Seçili taşların değeri.
    public var selectionValue: Int? {
        selection.first.flatMap { engine.state.grid[$0]?.value }
    }

    /// Bırakılırsa oluşacak değer (en az iki taş seçiliyken).
    public var previewResult: Int? {
        guard selection.count >= PathValidator.minimumLength, let value = selectionValue else { return nil }
        return value * 2
    }

    /// Bırakılırsa kazanılacak puan.
    public var previewPoints: Int? {
        guard let result = previewResult else { return nil }
        let points = ConnectScoring.points(resultValue: result, length: selection.count)
        return points.base + points.bonus
    }

    public func isSelected(_ cell: Cell) -> Bool {
        selection.contains(cell)
    }

    // MARK: - Sürükleme

    /// Parmağın altındaki hücre. Aynı hücrede kalmak, tahta dışı veya boşluk hiçbir şey yapmaz.
    ///  • İlk hücre: seçim başlar.
    ///  • Bir önceki hücreye dönmek: son seçim bırakılır (geri gitme).
    ///  • Zaten seçili başka bir hücre: yok sayılır (aynı taş ikinci kez seçilemez).
    ///  • Komşu ve aynı değerli hücre: seçime eklenir.
    public func dragEntered(_ cell: Cell) {
        guard acceptsInput else { return }
        let grid = engine.state.grid
        guard grid.contains(cell), grid[cell] != nil else { return }

        if selection.isEmpty {
            finishPendingAnimation()
            selection = [cell]
            return
        }
        if cell == selection.last { return }
        if selection.count >= 2, cell == selection[selection.count - 2] {
            selection.removeLast()
            return
        }
        if selection.contains(cell) { return }
        if PathValidator.canExtend(selection, with: cell, in: grid) {
            selection.append(cell)
        }
    }

    /// Parmak kalktı: bağlantı geçerliyse uygulanır.
    public func dragEnded() {
        let path = selection
        selection = []
        guard acceptsInput, !path.isEmpty else { return }
        guard path.count >= PathValidator.minimumLength else { return }   // tek dokunuş: sessizce iptal

        guard let outcome = engine.connect(path) else {
            rejectToken += 1
            return
        }
        session.handle(outcome.events)
        applyOutcome(outcome)
        if outcome.events.contains(.won), !winAcknowledged {
            showWinOverlay = true
        }
        persistSoon()
    }

    /// Sürükleme sistem tarafından iptal edildi (ör. bildirim, arama).
    public func dragCancelled() {
        selection = []
    }

    // MARK: - Eylemler

    public func undo() {
        finishPendingAnimation()
        selection = []
        guard engine.undo() else { return }
        lastScoreGain = 0
        rebuildTiles()
        syncFlags()
        persistSoon()
    }

    public func restart() {
        finishPendingAnimation()
        selection = []
        recordCurrentGameIfPlayed()
        engine.restart()
        startedAt = now()
        winAcknowledged = false
        showWinOverlay = false
        isPaused = false
        lastScoreGain = 0
        bestAtGameStart = session.bestScore
        bestScore = session.bestScore
        rebuildTiles()
        syncFlags()
        session.saveNow { persist() }
    }

    public func keepPlaying() {
        winAcknowledged = true
        showWinOverlay = false
        persistSoon()
    }

    public func pause() {
        guard !isGameOver, !showWinOverlay else { return }
        selection = []
        isPaused = true
    }

    public func resume() {
        isPaused = false
    }

    public func saveNow() {
        session.saveNow { persist() }
    }

    public func enterBackground() {
        finishPendingAnimation()
        selection = []
        if hasStarted { pause() }
        saveNow()
    }

    public var boardAccessibilityDescription: String {
        let grid = engine.state.grid
        return (0..<grid.size).map { row in
            (0..<grid.size).map { column in
                grid[Cell(row: row, column: column)].map { String($0.value) } ?? "–"
            }.joined(separator: ", ")
        }.joined(separator: "; ")
    }

    // MARK: - İç işler

    private func applyOutcome(_ outcome: ConnectMoveOutcome) {
        let previous = Dictionary(uniqueKeysWithValues: tiles.filter { !$0.isConsumed }.map { ($0.id, $0) })
        let spawned = Dictionary(uniqueKeysWithValues: outcome.spawns.map { ($0.tile.id, $0) })
        let consumed = Set(outcome.consumedIDs)

        var next: [ConnectTileItem] = outcome.consumedIDs.compactMap { id in
            guard var item = previous[id] else { return nil }
            item.cell = outcome.resultCell
            item.isConsumed = true
            item.isNew = false
            return item
        }

        for (cell, tile) in engine.state.grid.occupied where !consumed.contains(tile.id) {
            var item = previous[tile.id] ?? ConnectTileItem(id: tile.id, value: tile.value, cell: cell)
            item.value = tile.value
            item.cell = cell
            if let spawn = spawned[tile.id] {
                item.isNew = true
                item.dropRows = spawn.dropRows
            } else {
                item.isNew = false
            }
            if tile.id == outcome.resultID { item.mergePulse += 1 }
            next.append(item)
        }

        tiles = next
        lastScoreGain = outcome.scoreGained
        scoreGainToken += 1
        syncFlags()

        cleanupTask?.cancel()
        cleanupTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(Self.collapseDuration))
            guard !Task.isCancelled else { return }
            self?.removeConsumedTiles()
        }
    }

    private func finishPendingAnimation() {
        cleanupTask?.cancel()
        cleanupTask = nil
        removeConsumedTiles()
    }

    private func removeConsumedTiles() {
        if tiles.contains(where: \.isConsumed) {
            tiles.removeAll(where: \.isConsumed)
        }
    }

    private func rebuildTiles() {
        tiles = engine.state.grid.occupied.map { ConnectTileItem(id: $0.tile.id, value: $0.tile.value, cell: $0.cell) }
    }

    private func syncFlags() {
        let state = engine.state
        score = state.score
        bestScore = max(bestScore, session.bestScore, state.score)
        isNewBest = state.score > bestAtGameStart && state.score >= bestScore && state.score > 0
        canUndo = engine.canUndo
        isGameOver = state.isGameOver
        hasStarted = state.moveCount > 0
        if isGameOver { isPaused = false }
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
        let save = ConnectSave(
            state: engine.state,
            undoState: engine.undoState,
            startedAt: startedAt,
            winAcknowledged: winAcknowledged
        )
        do {
            try store.save(save, for: Self.gameID)
        } catch {
            assertionFailure("Connect kaydı yazılamadı: \(error)")
        }
    }
}
