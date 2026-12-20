import ConnectEngine
import Foundation

/// Connect 2248'in diske yazılan anlık görüntüsü (`Saves/connect.json`).
public struct ConnectSave: Codable, Equatable, Sendable {
    public var state: ConnectState
    public var undoState: ConnectState?
    public var startedAt: Date
    public var winAcknowledged: Bool

    public init(state: ConnectState, undoState: ConnectState?, startedAt: Date, winAcknowledged: Bool) {
        self.state = state
        self.undoState = undoState
        self.startedAt = startedAt
        self.winAcknowledged = winAcknowledged
    }
}
