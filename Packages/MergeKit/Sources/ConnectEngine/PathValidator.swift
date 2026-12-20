/// Bağlantı kuralları.
///
///  1. En az iki taş.
///  2. Bütün taşlar aynı değerde.
///  3. Art arda iki hücre yatay, dikey veya çapraz komşu.
///  4. Bir hücre aynı bağlantıda ikinci kez seçilemez.
public enum PathValidator {
    public enum Failure: Error, Equatable, Sendable {
        case tooShort
        case outOfBounds(Cell)
        case emptyCell(Cell)
        case notAdjacent(Cell, Cell)
        case repeated(Cell)
        case valueMismatch(Cell)
    }

    public static let minimumLength = 2

    /// Tam bir bağlantıyı doğrular.
    public static func validate(_ path: [Cell], in grid: ConnectGrid) -> Result<Int, Failure> {
        guard path.count >= minimumLength else { return .failure(.tooShort) }
        var seen = Set<Cell>()
        var value: Int?
        for (index, cell) in path.enumerated() {
            guard grid.contains(cell) else { return .failure(.outOfBounds(cell)) }
            guard let tile = grid[cell] else { return .failure(.emptyCell(cell)) }
            guard seen.insert(cell).inserted else { return .failure(.repeated(cell)) }
            if let value, tile.value != value { return .failure(.valueMismatch(cell)) }
            value = tile.value
            if index > 0, !path[index - 1].isAdjacent(to: cell) {
                return .failure(.notAdjacent(path[index - 1], cell))
            }
        }
        return .success(value ?? 0)
    }

    public static func isValid(_ path: [Cell], in grid: ConnectGrid) -> Bool {
        if case .success = validate(path, in: grid) { return true }
        return false
    }

    /// Sürükleme sırasında: `cell` mevcut yolun sonuna eklenebilir mi?
    public static func canExtend(_ path: [Cell], with cell: Cell, in grid: ConnectGrid) -> Bool {
        guard grid.contains(cell), let tile = grid[cell] else { return false }
        guard let last = path.last else { return true }
        guard !path.contains(cell), last.isAdjacent(to: cell) else { return false }
        return grid[last]?.value == tile.value
    }
}
