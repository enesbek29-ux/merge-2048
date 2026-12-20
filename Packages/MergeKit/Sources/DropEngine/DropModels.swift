import MergeCore

/// Oyun alanındaki tek bir sayı bloğu (daire). Koordinatlar dünya birimindedir:
/// x soldan sağa, y yukarıdan aşağıya artar.
public struct DropBody: Codable, Equatable, Sendable, Identifiable {
    public let id: Int
    public var value: Int
    public var x: Double
    public var y: Double
    public var vx: Double
    public var vy: Double
    public var radius: Double
    /// Oyuna girdiğinden beri geçen süre (sn).
    public var age: Double
    /// Tehlike çizgisinin üstünde kesintisiz geçirilen süre (sn).
    public var dangerTime: Double

    public init(id: Int, value: Int, x: Double, y: Double, radius: Double) {
        self.id = id
        self.value = value
        self.x = x
        self.y = y
        self.vx = 0
        self.vy = 0
        self.radius = radius
        self.age = 0
        self.dangerTime = 0
    }

    public var speed: Double { (vx * vx + vy * vy).squareRoot() }
}

/// Drop Mode fizik ve kural ayarları.
///
/// Oyun alanı sabit bir dünya ölçüsüdür (9 × 16 birim). Ekran bu alanı ölçekleyerek
/// çizer; böylece iPhone SE ile iPad Pro'da fizik birebir aynı davranır.
public struct DropConfig: Codable, Equatable, Sendable {
    public var width: Double = 9
    public var height: Double = 16
    /// Yeni bloğun bırakıldığı yükseklik (merkez).
    public var dropY: Double = 1.3
    /// Bu çizginin üstünde uzun süre kalan blok oyunu bitirir.
    public var dangerY: Double = 2.8
    public var gravity: Double = 34
    /// Sabit fizik adımı (sn). Kare hızından bağımsız, tekrarlanabilir sonuç verir.
    public var timeStep: Double = 1.0 / 120.0
    /// Çarpışma çözme yineleme sayısı; yüksek değer blokların iç içe girmesini önler.
    public var solverIterations: Int = 10
    public var damping: Double = 0.996
    public var maxSpeed: Double = 40
    /// İki bırakma arasındaki en kısa süre (sn).
    public var dropCooldown: Double = 0.45
    /// Yeni bırakılan blok bu süre boyunca tehlike kuralından muaftır (sn).
    public var dangerGrace: Double = 1.2
    /// Tehlike çizgisinin üstünde bu kadar kalan blok oyunu bitirir (sn).
    public var dangerLimit: Double = 2.0
    /// Aynı değerli iki bloğun "temas" sayılması için pay (birim).
    public var contactSlop: Double = 0.03

    public init() {}

    public static let standard = DropConfig()

    /// Değere göre blok yarıçapı: büyük sayılar daha büyük daireler.
    public func radius(for value: Int) -> Double {
        let level = Double(max(1, value.trailingZeroBitCount))   // 2 → 1, 4 → 2 …
        return min(1.75, 0.42 + 0.115 * (level - 1))
    }
}

/// Drop Mode'un kaydedilebilir tam durumu.
public struct DropState: Codable, Equatable, Sendable {
    public var config: DropConfig
    public var bodies: [DropBody]
    /// Şu an bırakılmayı bekleyen blok ve sıradaki blok.
    public var currentValue: Int
    public var nextValue: Int
    public var score: Int
    public var moveCount: Int
    public var mergeCount: Int
    public var highestTile: Int
    public var longestChain: Int
    /// Son bırakmadan beri art arda gerçekleşen birleşme sayısı.
    public var chainCount: Int
    public var hasWon: Bool
    public var isGameOver: Bool
    public var nextBodyID: Int
    public var time: Double
    public var lastDropTime: Double
    /// Sabit adım için birikmiş, henüz işlenmemiş süre.
    public var accumulator: Double
    public var rng: SeededRandom

    public init(config: DropConfig = .standard, rng: SeededRandom) {
        self.config = config
        self.bodies = []
        self.currentValue = 2
        self.nextValue = 2
        self.score = 0
        self.moveCount = 0
        self.mergeCount = 0
        self.highestTile = 0
        self.longestChain = 0
        self.chainCount = 0
        self.hasWon = false
        self.isGameOver = false
        self.nextBodyID = 1
        self.time = 0
        self.lastDropTime = -1_000
        self.accumulator = 0
        self.rng = rng
    }
}

/// Fizik adımında gerçekleşen bir birleşme (animasyon için).
public struct DropMerge: Equatable, Sendable {
    public let consumedIDs: [Int]
    public let resultID: Int
    public let value: Int
    public let x: Double
    public let y: Double
    public let chainIndex: Int
    public let points: Int
}
