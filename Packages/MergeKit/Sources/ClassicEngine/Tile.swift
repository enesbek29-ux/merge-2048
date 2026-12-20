/// Tahtadaki tek bir sayı taşı.
///
/// `id`, taşın ömrü boyunca sabittir; arayüz taşları bu kimlikle izleyerek
/// hareket animasyonu oynatır. Birleşmede hayatta kalan taş kimliğini korur.
public struct Tile: Codable, Equatable, Hashable, Sendable, Identifiable {
    public let id: Int
    public var value: Int

    public init(id: Int, value: Int) {
        self.id = id
        self.value = value
    }
}

/// Tahtadaki bir hücrenin konumu. `row` yukarıdan, `column` soldan başlar.
public struct Position: Codable, Hashable, Sendable, CustomStringConvertible {
    public let row: Int
    public let column: Int

    public init(row: Int, column: Int) {
        self.row = row
        self.column = column
    }

    public var description: String { "(\(row),\(column))" }
}
