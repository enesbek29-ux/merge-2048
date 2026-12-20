/// Bütün oyun motorlarının uyduğu ortak biçim.
///
/// Protokol yalnızca biçimi birleştirir; kurallar, durum yapısı ve hamle tipi
/// her motorun kendi modülündedir. Motorlar saf Swift'tir: SwiftUI, SpriteKit,
/// dosya sistemi veya başka bir motoru import etmez.
public protocol GameEngine: Sendable {
    associatedtype State: Codable & Equatable & Sendable
    associatedtype Action: Sendable

    /// Motorun şu anki durumu.
    var state: State { get }

    /// Hamleyi uygular. Geçersiz hamle durumu değiştirmez ve boş liste döndürür.
    mutating func apply(_ action: Action) -> [GameEvent]

    /// Son hamleyi geri alır. Geri alınacak hamle yoksa `false` döner.
    @discardableResult
    mutating func undo() -> Bool

    /// Geri alınabilecek bir hamle var mı?
    var canUndo: Bool { get }
}
