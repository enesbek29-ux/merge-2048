/// Tohumlanabilir, kaydedilebilir rastgele sayı üreteci (SplitMix64).
///
/// Durumu `Codable` olduğu için oyun anlık görüntüsüyle birlikte saklanır.
/// Böylece:
///  • Testler sabit tohumla tekrarlanabilir.
///  • Undo, yeni taşı "yeniden zarlatmak" için kullanılamaz: geri alınan hamle
///    tekrar yapıldığında aynı taş aynı yere gelir.
public struct SeededRandom: RandomNumberGenerator, Codable, Equatable, Sendable {
    public private(set) var state: UInt64

    public init(seed: UInt64) {
        self.state = seed
    }

    /// Sistem rastgeleliğiyle tohumlanmış yeni bir üreteç.
    public static func system() -> SeededRandom {
        var generator = SystemRandomNumberGenerator()
        return SeededRandom(seed: generator.next())
    }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
