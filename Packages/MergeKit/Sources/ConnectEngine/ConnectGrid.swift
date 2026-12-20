/// Connect tahtasındaki bir hücre. `row` yukarıdan, `column` soldan başlar.
public struct Cell: Codable, Hashable, Sendable, CustomStringConvertible {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }

    public var description: String { "(\(row),\(column))" }

    /// Yatay, dikey veya çapraz komşu mu? (8 yön)
    public func isAdjacent(to other: Cell) -> Bool {
        let dr = abs(row - other.row)
        let dc = abs(column - other.column)
        return max(dr, dc) == 1
    }
}

/// Connect taşı. `id` ömrü boyunca sabittir (animasyon için).
public struct ConnectTile: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public var value: Int

    public init(id: Int, value: Int) {
        self.id = id
        self.value = value
    }
}

/// Kare Connect tahtası. Bir hamle sonunda tahta her zaman tamamen doludur.
public struct ConnectGrid: Codable, Equatable, Sendable {
    public static let defaultSize = 5

    public let size: Int
    public private(set) var cells: [ConnectTile?]

    public init(size: Int = ConnectGrid.defaultSize) {
        precondition(size >= 2, "Tahta en az 2x2 olmalı")
        self.size = size
        self.cells = Array(repeating: nil, count: size * size)
    }

    /// Testler için: satır satır değerlerle tahta kurar (`0` = boş). Kimlikler 1'den başlar.
    public init(values: [[Int]]) {
        let size = values.count
        precondition(values.allSatisfy { $0.count == size }, "Tahta kare olmalı")
        self.init(size: size)
        var nextID = 1
        for (row, line) in values.enumerated() {
            for (column, value) in line.enumerated() where value != 0 {
                self[Cell(row: row, column: column)] = ConnectTile(id: nextID, value: value)
                nextID += 1
            }
        }
    }

    public subscript(cell: Cell) -> ConnectTile? {
        get { cells[index(of: cell)] }
        set { cells[index(of: cell)] = newValue }
    }

    public func contains(_ cell: Cell) -> Bool {
        (0..<size).contains(cell.row) && (0..<size).contains(cell.column)
    }

    public var allCells: [Cell] {
        (0..<size).flatMap { row in (0..<size).map { Cell(row: row, column: $0) } }
    }

    public var occupied: [(cell: Cell, tile: ConnectTile)] {
        allCells.compactMap { cell in self[cell].map { (cell, $0) } }
    }

    public var highestValue: Int {
        cells.compactMap { $0?.value }.max() ?? 0
    }

    public var values: [[Int]] {
        (0..<size).map { row in (0..<size).map { self[Cell(row: row, column: $0)]?.value ?? 0 } }
    }

    /// Tahta içindeki 8 komşu.
    public func neighbors(of cell: Cell) -> [Cell] {
        var result: [Cell] = []
        for dr in -1...1 {
            for dc in -1...1 where !(dr == 0 && dc == 0) {
                let neighbor = Cell(row: cell.row + dr, column: cell.column + dc)
                if contains(neighbor) { result.append(neighbor) }
            }
        }
        return result
    }

    private func index(of cell: Cell) -> Int {
        precondition(contains(cell), "Tahta dışı hücre: \(cell)")
        return cell.row * size + cell.column
    }
}
