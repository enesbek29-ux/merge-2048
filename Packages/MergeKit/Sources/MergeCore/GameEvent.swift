/// Bir motorun bir hamle sonunda yaydığı olaylar.
///
/// Motorlar ses, haptik, istatistik veya kayıt sisteminden habersizdir; yalnızca
/// bu olayları üretir. `SessionCoordinator` olayları ilgili servislere dağıtır.
public enum GameEvent: Sendable, Equatable {
    /// Taşlar hareket etti (en az bir taş yer değiştirdi veya birleşti).
    case moved
    /// `count` adet taş birleşerek `value` değerinde yeni bir taş oluşturdu.
    case merged(value: Int, count: Int)
    /// Tahtaya yeni bir taş eklendi.
    case spawned(value: Int)
    /// Skor değişti.
    case scoreChanged(total: Int, delta: Int)
    /// Zincir: Connect'te bağlantı uzunluğu, Drop'ta zincirleme birleşme sayısı.
    case chain(length: Int)
    /// Bu oyunda ilk kez bu değerde bir taşa ulaşıldı.
    case reachedTile(Int)
    /// Kazanma koşulu bu oyunda ilk kez sağlandı (oyun devam edebilir).
    case won
    /// Geçerli hamle kalmadı.
    case gameOver
    /// Son hamle geri alındı.
    case undone
}
