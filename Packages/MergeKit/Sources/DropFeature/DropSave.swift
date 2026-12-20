import DropEngine
import Foundation

/// Drop Mode'un diske yazılan anlık görüntüsü (`Saves/drop.json`).
///
/// Fizik durumu (konumlar, hızlar, zamanlayıcılar) eksiksiz saklanır; oyun açıldığında
/// bloklar kaldıkları yerden, aynı hızla devam eder.
public struct DropSave: Codable, Equatable, Sendable {
    public var state: DropState
    public var undoState: DropState?
    public var startedAt: Date
    public var winAcknowledged: Bool

    public init(state: DropState, undoState: DropState?, startedAt: Date, winAcknowledged: Bool) {
        self.state = state
        self.undoState = undoState
        self.startedAt = startedAt
        self.winAcknowledged = winAcknowledged
    }
}
