import ClassicEngine
import Foundation

/// Classic 2048'in diske yazılan anlık görüntüsü (`Saves/classic.json`).
public struct ClassicSave: Codable, Equatable, Sendable {
    public var state: ClassicState
    public var undoState: ClassicState?
    public var startedAt: Date
    /// Oyuncu 2048 ekranını gördü ve "Devam et" dedi; ekran tekrar gösterilmez.
    public var winAcknowledged: Bool

    public init(state: ClassicState, undoState: ClassicState?, startedAt: Date, winAcknowledged: Bool) {
        self.state = state
        self.undoState = undoState
        self.startedAt = startedAt
        self.winAcknowledged = winAcknowledged
    }
}
