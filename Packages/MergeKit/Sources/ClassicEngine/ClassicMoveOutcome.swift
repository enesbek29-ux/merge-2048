import MergeCore

/// Bir hamlenin ayrıntısı. Arayüz animasyonları bunu kullanır; oyun mantığı
/// zaten `ClassicState` içinde güncellenmiştir.
public struct ClassicMoveOutcome: Equatable, Sendable {
    public struct TileMove: Equatable, Sendable {
        public let tileID: Int
        public let from: Position
        public let to: Position
    }

    public struct TileMerge: Equatable, Sendable {
        /// Kimliğini koruyan, değeri iki katına çıkan taş.
        public let survivorID: Int
        /// Hayatta kalan taşın üzerine kayıp kaybolan taş.
        public let consumedID: Int
        public let at: Position
        public let value: Int
    }

    public struct Spawn: Equatable, Sendable {
        public let tile: Tile
        public let at: Position
    }

    public let direction: Direction
    public let moves: [TileMove]
    public let merges: [TileMerge]
    public let spawned: Spawn?
    public let scoreGained: Int
    public let events: [GameEvent]
}
