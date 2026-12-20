/// Oyun olaylarını dinleyen ortak servisler (başarımlar, günlük hedef, ses ve titreşim).
///
/// Motorlar ve ViewModel'ler bu servisleri tanımaz: olaylar `SessionCoordinator`
/// üzerinden tüm gözlemcilere dağıtılır. Yeni bir servis eklemek için oyun koduna
/// dokunmak gerekmez.
@MainActor
public protocol GameEventObserver: AnyObject {
    /// Bir hamle veya fizik adımında oluşan olaylar.
    func gameEvents(_ events: [GameEvent], in game: GameID)
    /// Bir oyun kayda geçti (bitti ya da yeniden başlatıldı).
    func gameFinished(_ summary: GameSummary)
}

public extension GameEventObserver {
    func gameFinished(_ summary: GameSummary) {}
}
