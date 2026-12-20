import Foundation
import MergeCore
import Testing

@Suite("SeededRandom")
struct SeededRandomTests {
    @Test("Aynı tohum aynı diziyi üretir")
    func determinism() {
        var a = SeededRandom(seed: 42)
        var b = SeededRandom(seed: 42)
        for _ in 0..<1_000 {
            #expect(a.next() == b.next())
        }
    }

    @Test("Farklı tohumlar farklı dizi üretir")
    func differentSeeds() {
        var a = SeededRandom(seed: 1)
        var b = SeededRandom(seed: 2)
        let first = (0..<10).map { _ in a.next() }
        let second = (0..<10).map { _ in b.next() }
        #expect(first != second)
    }

    @Test("Kaydedilip yüklenen üreteç kaldığı yerden devam eder")
    func codableRoundTrip() throws {
        var original = SeededRandom(seed: 7)
        _ = original.next()
        let data = try JSONEncoder().encode(original)
        var restored = try JSONDecoder().decode(SeededRandom.self, from: data)
        #expect(original.next() == restored.next())
    }
}
