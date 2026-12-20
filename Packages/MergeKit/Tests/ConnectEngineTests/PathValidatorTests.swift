@testable import ConnectEngine
import Testing

@Suite("PathValidator – bağlantı kuralları")
struct PathValidatorTests {
    let grid = ConnectGrid(values: [
        [2, 2, 4, 8, 8],
        [2, 4, 4, 8, 16],
        [4, 2, 2, 16, 16],
        [8, 8, 2, 32, 2],
        [16, 4, 4, 2, 2],
    ])

    private func c(_ r: Int, _ k: Int) -> Cell { Cell(row: r, column: k) }

    @Test("Yatay bağlantı geçerli")
    func horizontal() {
        #expect(PathValidator.validate([c(0, 0), c(0, 1)], in: grid) == .success(2))
    }

    @Test("Dikey bağlantı geçerli")
    func vertical() {
        #expect(PathValidator.validate([c(0, 0), c(1, 0)], in: grid) == .success(2))
    }

    @Test("Çapraz bağlantı geçerli")
    func diagonal() {
        #expect(PathValidator.validate([c(0, 1), c(1, 0)], in: grid) == .success(2))
        #expect(PathValidator.validate([c(1, 1), c(0, 2)], in: grid) == .success(4))
        #expect(PathValidator.validate([c(2, 2), c(3, 2), c(4, 3)], in: grid) == .success(2))
    }

    @Test("Uzun, yön değiştiren bağlantı geçerli")
    func longPath() {
        // 2'ler: (0,0) → (0,1) → (1,0)
        #expect(PathValidator.validate([c(0, 0), c(0, 1), c(1, 0)], in: grid) == .success(2))
        // 16'lar: (1,4) → (2,4) → (2,3)
        #expect(PathValidator.validate([c(1, 4), c(2, 4), c(2, 3)], in: grid) == .success(16))
    }

    @Test("Tek taşlık bağlantı reddedilir")
    func tooShort() {
        #expect(PathValidator.validate([c(0, 0)], in: grid) == .failure(.tooShort))
        #expect(PathValidator.validate([], in: grid) == .failure(.tooShort))
    }

    @Test("Komşu olmayan hücre reddedilir")
    func notAdjacent() {
        #expect(PathValidator.validate([c(0, 0), c(2, 1)], in: grid) == .failure(.notAdjacent(c(0, 0), c(2, 1))))
        #expect(PathValidator.validate([c(0, 3), c(0, 4), c(0, 3)], in: grid) == .failure(.repeated(c(0, 3))))
    }

    @Test("Aynı hücre ikinci kez seçilemez")
    func repeated() {
        #expect(PathValidator.validate([c(0, 0), c(0, 1), c(0, 0)], in: grid) == .failure(.repeated(c(0, 0))))
    }

    @Test("Farklı değerli hücre reddedilir")
    func mismatch() {
        #expect(PathValidator.validate([c(0, 1), c(0, 2)], in: grid) == .failure(.valueMismatch(c(0, 2))))
    }

    @Test("Tahta dışı hücre reddedilir")
    func outOfBounds() {
        #expect(PathValidator.validate([c(0, 0), c(-1, 0)], in: grid) == .failure(.outOfBounds(c(-1, 0))))
    }

    @Test("Sürüklerken uzatma kuralları")
    func canExtend() {
        #expect(PathValidator.canExtend([], with: c(0, 0), in: grid))
        #expect(PathValidator.canExtend([c(0, 0)], with: c(1, 0), in: grid))
        #expect(PathValidator.canExtend([c(0, 0)], with: c(0, 1), in: grid))
        #expect(!PathValidator.canExtend([c(0, 0)], with: c(1, 1), in: grid), "Farklı değer")
        #expect(!PathValidator.canExtend([c(0, 0), c(0, 1)], with: c(0, 0), in: grid), "Tekrar")
        #expect(!PathValidator.canExtend([c(0, 0)], with: c(2, 2), in: grid), "Komşu değil")
        #expect(!PathValidator.canExtend([c(0, 0)], with: c(5, 5), in: grid), "Tahta dışı")
    }

    @Test("Komşuluk 8 yönlüdür")
    func adjacency() {
        let center = c(2, 2)
        let around = [c(1, 1), c(1, 2), c(1, 3), c(2, 1), c(2, 3), c(3, 1), c(3, 2), c(3, 3)]
        #expect(around.allSatisfy { center.isAdjacent(to: $0) })
        #expect(!center.isAdjacent(to: center))
        #expect(!center.isAdjacent(to: c(0, 2)))
        #expect(!center.isAdjacent(to: c(4, 4)))
        #expect(grid.neighbors(of: c(0, 0)).count == 3)
        #expect(grid.neighbors(of: center).count == 8)
    }
}
