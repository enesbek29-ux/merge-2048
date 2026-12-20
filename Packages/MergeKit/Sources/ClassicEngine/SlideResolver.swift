/// Tek bir hattın (satır veya sütun) kaydırılmasını çözer.
///
/// Kurallar:
///  1. Taşlar duvara doğru boşlukları kapatarak kayar.
///  2. Duvara en yakın taştan başlayarak, aynı değerli iki komşu taş birleşir.
///  3. Bir taş aynı hamlede ikinci kez birleşemez: `[4, 4, 8]` → `[8, 8]`, `[16]` değil.
///  4. Duvara yakın olan taş kimliğini korur (hayatta kalan), diğeri tüketilir.
public enum SlideResolver {
    public struct Movement: Equatable, Sendable {
        public let tileID: Int
        public let from: Int
        public let to: Int
    }

    public struct Merge: Equatable, Sendable {
        public let survivorID: Int
        public let consumedID: Int
        public let at: Int
        public let value: Int
    }

    public struct Result: Equatable, Sendable {
        /// Hattın yeni hali; indeks 0 duvar tarafıdır.
        public let tiles: [Tile?]
        /// Yer değiştiren taşlar (tüketilen taşlar dahil).
        public let movements: [Movement]
        public let merges: [Merge]

        public var changed: Bool { !movements.isEmpty || !merges.isEmpty }
        public var scoreGained: Int { merges.reduce(0) { $0 + $1.value } }
    }

    public static func resolve(_ line: [Tile?]) -> Result {
        let present: [(index: Int, tile: Tile)] = line.enumerated().compactMap { index, tile in
            tile.map { (index, $0) }
        }

        var output = [Tile?](repeating: nil, count: line.count)
        var movements: [Movement] = []
        var merges: [Merge] = []
        var target = 0
        var i = 0

        while i < present.count {
            let current = present[i]
            if i + 1 < present.count, present[i + 1].tile.value == current.tile.value {
                let next = present[i + 1]
                let value = current.tile.value * 2
                output[target] = Tile(id: current.tile.id, value: value)
                if current.index != target {
                    movements.append(Movement(tileID: current.tile.id, from: current.index, to: target))
                }
                movements.append(Movement(tileID: next.tile.id, from: next.index, to: target))
                merges.append(Merge(survivorID: current.tile.id, consumedID: next.tile.id, at: target, value: value))
                i += 2
            } else {
                output[target] = current.tile
                if current.index != target {
                    movements.append(Movement(tileID: current.tile.id, from: current.index, to: target))
                }
                i += 1
            }
            target += 1
        }

        return Result(tiles: output, movements: movements, merges: merges)
    }
}
