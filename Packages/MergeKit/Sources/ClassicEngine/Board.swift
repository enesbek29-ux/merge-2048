/// Kare bir oyun tahtası. Classic 2048'de boyut 4'tür.
public struct Board: Codable, Equatable, Sendable {
    public static let classicSize = 4

    public let size: Int
    public private(set) var cells: [Tile?]

    public init(size: Int = Board.classicSize) {
        precondition(size >= 2, "Tahta en az 2x2 olmalı")
        self.size = size
        self.cells = Array(repeating: nil, count: size * size)
    }

    /// Testler için: satır satır değerlerle tahta kurar (`0` = boş).
    /// Taş kimlikleri 1'den başlayarak satır sırasıyla verilir.
    public init(values: [[Int]]) {
        let size = values.count
        precondition(values.allSatisfy { $0.count == size }, "Tahta kare olmalı")
        self.init(size: size)
        var nextID = 1
        for (row, line) in values.enumerated() {
            for (column, value) in line.enumerated() where value != 0 {
                self[Position(row: row, column: column)] = Tile(id: nextID, value: value)
                nextID += 1
            }
        }
    }

    public subscript(position: Position) -> Tile? {
        get { cells[index(of: position)] }
        set { cells[index(of: position)] = newValue }
    }

    public func contains(_ position: Position) -> Bool {
        (0..<size).contains(position.row) && (0..<size).contains(position.column)
    }

    /// Boş hücreler, satır sırasıyla.
    public var emptyPositions: [Position] {
        allPositions.filter { self[$0] == nil }
    }

    /// Tüm hücreler, satır sırasıyla.
    public var allPositions: [Position] {
        (0..<size).flatMap { row in (0..<size).map { Position(row: row, column: $0) } }
    }

    /// Taş içeren hücreler.
    public var occupied: [(position: Position, tile: Tile)] {
        allPositions.compactMap { position in self[position].map { (position, $0) } }
    }

    public var highestValue: Int {
        cells.compactMap { $0?.value }.max() ?? 0
    }

    /// Testler ve hata ayıklama için değer matrisi (`0` = boş).
    public var values: [[Int]] {
        (0..<size).map { row in (0..<size).map { self[Position(row: row, column: $0)]?.value ?? 0 } }
    }

    /// Verilen yönde kaydırma için hatlar. Her hattın ilk elemanı, taşların
    /// doğru aktığı duvarın yanındaki hücredir.
    public func lines(toward direction: Direction) -> [[Position]] {
        let indices = Array(0..<size)
        switch direction {
        case .left:
            return indices.map { row in indices.map { Position(row: row, column: $0) } }
        case .right:
            return indices.map { row in indices.reversed().map { Position(row: row, column: $0) } }
        case .up:
            return indices.map { column in indices.map { Position(row: $0, column: column) } }
        case .down:
            return indices.map { column in indices.reversed().map { Position(row: $0, column: column) } }
        }
    }

    private func index(of position: Position) -> Int {
        precondition(contains(position), "Tahta dışı konum: \(position)")
        return position.row * size + position.column
    }
}
