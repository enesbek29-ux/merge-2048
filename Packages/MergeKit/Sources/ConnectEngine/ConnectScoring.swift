/// Connect skor kuralı.
///
/// Sonuç taşının değeri temel puandır. Üç ve daha uzun bağlantılarda her ek taş
/// temel puanın yarısı kadar bonus ekler:
///   2 taş → ×1, 3 taş → ×1,5, 4 taş → ×2, 5 taş → ×2,5 …
public enum ConnectScoring {
    public static func points(resultValue: Int, length: Int) -> (base: Int, bonus: Int) {
        let extra = max(0, length - 2)
        return (resultValue, resultValue * extra / 2)
    }
}
