import ClassicEngine
import Foundation
import GameShell
import MergeCore
import Observation
import Persistence

/// Ekranda çizilen tek bir taş.
public struct TileItem: Identifiable, Equatable, Sendable {
    public let id: Int
    public var value: Int
    public var position: Position
    /// Birleşmede tüketilen taş: hedefe kayar, kayma bitince kaldırılır.
    public var isConsumed: Bool = false
    /// Değiştikçe taş "pop" animasyonu oynatır.
    public var mergePulse: Int = 0
    /// Bu hamlede yeni eklenen taş (belirme animasyonu).
    public var isNew: Bool = false
}

/// Classic 2048 ekranının durumu ve eylemleri.
///
/// Oyun mantığı tamamen `ClassicEngine` içindedir. ViewModel yalnızca:
///  • kullanıcı hareketini motora iletir,
///  • motor durumunu ekranda çizilecek taşlara dönüştürür,
///  • olayları `SessionCoordinator`'a verir (best skor, kayıt, otomatik kayıt).
@MainActor
@Observable
public final class ClassicViewModel: Identifiable {
    public static let gameID = GameID.classic
    /// Kayma animasyonunun süresi; tüketilen taşlar bu süre sonunda kaldırılır.
    public static let slideDuration: Double = 0.12

    public private(set) var tiles: [TileItem] = []
    public private(set) var score = 0
    public private(set) var bestScore = 0
    public private(set) var canUndo = false
    public private(set) var isGameOver = false
    public private(set) var showWinOverlay = false
    public private(set) var isNewBest = false
    public private(set) var hasStarted = false
    public private(set) var isPaused = false
    /// Son hamlede kazanılan puan ("+16" göstergesi için) ve her hamlede artan sayaç.
    public private(set) var lastScoreGain = 0
    public private(set) var scoreGainToken = 0

    public var boardSize: Int { engine.state.board.size }

    private var engine: ClassicEngine
    private var startedAt: Date
    private var winAcknowledged: Bool
    private var bestAtGameStart: Int
    private let store: SnapshotStore
    private let session: SessionCoordinator
    private let now: () -> Date
    private var cleanupTask: Task<Void, Never>?

    /// - Parameters:
    ///   - engine: Verilirse kayıt yüklenmez (testler ve önizlemeler için).
    public init(
        store: SnapshotStore,
        records: any RecordStoring,
        observers: [any GameEventObserver] = [],
        engine: ClassicEngine? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        let session = SessionCoordinator(gameID: Self.gameID, records: records, observers: observers)
        let loadedEngine: ClassicEngine
        let loadedStart: Date
        let loadedWinAcknowledged: Bool

        if let engine {
            loadedEngine = engine
            loadedStart = now()
            loadedWinAcknowledged = engine.state.hasWon
        } else if case .loaded(let save) = store.load(ClassicSave.self, for: Self.gameID) {
            loadedEngine = ClassicEngine(state: save.state, undoState: save.undoState)
            loadedStart = save.startedAt
            loadedWinAcknowledged = save.winAcknowledged
        } else {
            // Kayıt yok veya bozuktu (bozuk dosya karantinaya alındı): yeni oyun.
            loadedEngine = ClassicEngine()
            loadedStart = now()
            loadedWinAcknowledged = false
        }

        self.store = store
        self.session = session
        self.now = now
        self.engine = loadedEngine
        self.startedAt = loadedStart
        self.winAcknowledged = loadedWinAcknowledged
        self.bestAtGameStart = session.bestScore
        self.bestScore = max(session.bestScore, loadedEngine.state.score)
        rebuildTiles()
        syncFlags()
    }

    /// Classic için devam ettirilebilecek bir kayıt var mı?
    public static func hasSavedGame(in store: SnapshotStore) -> Bool {
        store.hasSnapshot(for: gameID)
    }

    /// Ekranda bir modal varken hamle kabul edilmez.
    public var acceptsInput: Bool {
        !isPaused && !showWinOverlay && !isGameOver
    }

    // MARK: - Eylemler

    public func swipe(_ direction: Direction) {
        guard acceptsInput else { return }
        finishPendingAnimation()
        guard let outcome = engine.move(direction) else { return }

        session.handle(outcome.events)
        applyOutcome(outcome)

        if outcome.events.contains(.won), !winAcknowledged {
            showWinOverlay = true
        }
        persistSoon()
    }

    public func undo() {
        finishPendingAnimation()
        guard engine.undo() else { return }
        lastScoreGain = 0
        rebuildTiles()
        syncFlags()
        persistSoon()
    }

    /// Yeni oyun. Oynanmış (en az bir hamle yapılmış) oyun istatistiklere kaydedilir.
    public func restart() {
        finishPendingAnimation()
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

    /// 2048 sonrası oynamaya devam.
    public func keepPlaying() {
        winAcknowledged = true
        showWinOverlay = false
        persistSoon()
    }

    public func pause() {
        guard !isGameOver, !showWinOverlay else { return }
        isPaused = true
    }

    public func resume() {
        isPaused = false
    }

    /// Bekleyen kaydı beklemeden yazar (arka plana geçiş, menüye dönüş).
    public func saveNow() {
        session.saveNow { persist() }
    }

    /// Uygulama arka plana geçerken: kaydet ve (oyun sürüyorsa) duraklat.
    public func enterBackground() {
        finishPendingAnimation()
        if hasStarted { pause() }
        saveNow()
    }

    /// Oyunu VoiceOver için satır satır anlatır.
    public var boardAccessibilityDescription: String {
        let board = engine.state.board
        return (0..<board.size).map { row in
            (0..<board.size).map { column in
                board[Position(row: row, column: column)].map { String($0.value) } ?? "–"
            }.joined(separator: ", ")
        }.joined(separator: "; ")
    }

    // MARK: - İç işler

    private func applyOutcome(_ outcome: ClassicMoveOutcome) {
        let previous = Dictionary(uniqueKeysWithValues: tiles.filter { !$0.isConsumed }.map { ($0.id, $0) })
        let survivors = Set(outcome.merges.map(\.survivorID))
        let spawnedID = outcome.spawned?.tile.id

        // Tüketilen taşlar önce çizilir (altta kalır), hedef konuma kayar.
        var next: [TileItem] = outcome.merges.compactMap { merge in
            guard var item = previous[merge.consumedID] else { return nil }
            item.position = merge.at
            item.isConsumed = true
            item.isNew = false
            return item
        }

        for (position, tile) in engine.state.board.occupied {
            var item = previous[tile.id] ?? TileItem(id: tile.id, value: tile.value, position: position)
            item.value = tile.value
            item.position = position
            item.isNew = tile.id == spawnedID
            if survivors.contains(tile.id) { item.mergePulse += 1 }
            next.append(item)
        }

        tiles = next
        if outcome.scoreGained > 0 {
            lastScoreGain = outcome.scoreGained
            scoreGainToken += 1
        }
        syncFlags()

        if !outcome.merges.isEmpty {
            cleanupTask?.cancel()
            cleanupTask = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(Self.slideDuration))
                guard !Task.isCancelled else { return }
                self?.removeConsumedTiles()
            }
        }
    }

    /// Önceki hamlenin animasyonu bitmeden yeni hamle gelirse tüketilen taşları hemen kaldırır.
    /// Oyun mantığı zaten güncel olduğu için hızlı dokunuşlar çift hamle üretmez.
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
        tiles = engine.state.board.occupied.map { TileItem(id: $0.tile.id, value: $0.tile.value, position: $0.position) }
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
            won: state.hasWon
        ))
    }

    private func persistSoon() {
        session.scheduleSave { [weak self] in self?.persist() }
    }

    private func persist() {
        let save = ClassicSave(
            state: engine.state,
            undoState: engine.undoState,
            startedAt: startedAt,
            winAcknowledged: winAcknowledged
        )
        do {
            try store.save(save, for: Self.gameID)
        } catch {
            // Disk hatası oyunu durdurmaz; bir sonraki hamlede yeniden denenir.
            assertionFailure("Classic kaydı yazılamadı: \(error)")
        }
    }
}
