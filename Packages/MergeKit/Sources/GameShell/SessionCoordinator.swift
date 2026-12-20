import Foundation
import MergeCore
import Persistence

/// Bir oyun oturumunun motor dışı işlerini yürütür: best skor, kayıt, otomatik kayıt.
///
/// Motorlar bu sınıftan habersizdir. ViewModel motordan gelen `GameEvent` listesini
/// buraya iletir; koordinatör olayları kayıt deposuna ve tüm gözlemcilere
/// (başarımlar, günlük hedef, ses ve titreşim) dağıtır.
@MainActor
public final class SessionCoordinator {
    public let gameID: GameID
    private let records: any RecordStoring
    private let observers: [any GameEventObserver]
    private var saveTask: Task<Void, Never>?

    /// Otomatik kayıt gecikmesi: art arda hamlelerde diske her seferinde yazılmaz.
    public var autosaveDelay: Duration = .milliseconds(500)

    public init(gameID: GameID, records: any RecordStoring, observers: [any GameEventObserver] = []) {
        self.gameID = gameID
        self.records = records
        self.observers = observers
    }

    public var bestScore: Int {
        records.summary(for: gameID).bestScore
    }

    /// Motor olaylarını işler. Skor best'i geçtiyse best hemen güncellenir.
    public func handle(_ events: [GameEvent]) {
        for event in events {
            if case .scoreChanged(let total, _) = event {
                records.updateBestScoreIfHigher(total, for: gameID)
            }
        }
        guard !events.isEmpty else { return }
        for observer in observers {
            observer.gameEvents(events, in: gameID)
        }
    }

    /// Biten veya yarıda bırakılıp yeniden başlatılan oyunu kalıcı kayda ekler.
    public func finish(_ summary: GameSummary) {
        records.record(summary)
        for observer in observers {
            observer.gameFinished(summary)
        }
    }

    /// Kısa bir gecikmeyle kaydeder; yeni çağrı önceki bekleyen kaydı iptal eder.
    public func scheduleSave(_ save: @escaping @MainActor () -> Void) {
        saveTask?.cancel()
        let delay = autosaveDelay
        saveTask = Task { @MainActor in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            save()
        }
    }

    /// Bekleyen kaydı iptal edip hemen kaydeder (arka plana geçiş, menüye dönüş).
    public func saveNow(_ save: () -> Void) {
        saveTask?.cancel()
        saveTask = nil
        save()
    }
}
