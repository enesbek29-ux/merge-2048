@testable import ClassicEngine
import Testing

@Suite("SlideResolver – tek hat")
struct SlideResolverTests {
    /// Değerlerden hat kurar; kimlikler 1'den başlar (0 = boş).
    private func line(_ values: [Int]) -> [Tile?] {
        var id = 0
        return values.map { value in
            guard value != 0 else { return nil }
            id += 1
            return Tile(id: id, value: value)
        }
    }

    private func values(_ tiles: [Tile?]) -> [Int] {
        tiles.map { $0?.value ?? 0 }
    }

    @Test("Tablo tabanlı kaydırma durumları", arguments: [
        ([0, 0, 0, 0], [0, 0, 0, 0]),
        ([2, 0, 0, 0], [2, 0, 0, 0]),
        ([0, 0, 0, 2], [2, 0, 0, 0]),
        ([2, 0, 2, 0], [4, 0, 0, 0]),
        ([2, 2, 2, 2], [4, 4, 0, 0]),
        ([2, 2, 4, 4], [4, 8, 0, 0]),
        ([4, 4, 4, 0], [8, 4, 0, 0]),
        ([2, 4, 2, 4], [2, 4, 2, 4]),
        ([4, 4, 8, 0], [8, 8, 0, 0]),       // bir taş aynı hamlede ikinci kez birleşmez
        ([8, 4, 4, 0], [8, 8, 0, 0]),
        ([2, 2, 2, 0], [4, 2, 0, 0]),
        ([0, 2, 2, 2], [4, 2, 0, 0]),
        ([1024, 1024, 0, 0], [2048, 0, 0, 0]),
    ])
    func cases(input: [Int], expected: [Int]) {
        let result = SlideResolver.resolve(line(input))
        #expect(values(result.tiles) == expected)
    }

    @Test("Duvara yakın taş kimliğini korur, diğeri tüketilir")
    func survivorKeepsIdentity() {
        let result = SlideResolver.resolve(line([0, 2, 0, 2]))   // kimlikler: 1 (indeks 1), 2 (indeks 3)
        #expect(result.tiles[0] == Tile(id: 1, value: 4))
        #expect(result.merges == [.init(survivorID: 1, consumedID: 2, at: 0, value: 4)])
        #expect(result.movements.contains(.init(tileID: 1, from: 1, to: 0)))
        #expect(result.movements.contains(.init(tileID: 2, from: 3, to: 0)))
    }

    @Test("Skor, birleşen taşların yeni değerleri toplamıdır")
    func score() {
        #expect(SlideResolver.resolve(line([2, 2, 4, 4])).scoreGained == 12)
        #expect(SlideResolver.resolve(line([2, 4, 8, 16])).scoreGained == 0)
    }

    @Test("Hareket olmayan hat değişmiş sayılmaz")
    func unchanged() {
        #expect(!SlideResolver.resolve(line([2, 4, 8, 0])).changed)
        #expect(!SlideResolver.resolve(line([0, 0, 0, 0])).changed)
        #expect(SlideResolver.resolve(line([0, 2, 0, 0])).changed)
    }
}
