import ClassicFeature
import ConnectFeature
import DropFeature
import MergeCore
import Observation
import SwiftUI

/// Oyunları açan ortak nokta: Ana sayfa ve Oyunlar sekmesi aynı başlatıcıyı kullanır.
@MainActor
@Observable
final class GameLauncher {
    /// Tam ekran açılan oyun.
    enum ActiveGame: Identifiable {
        case classic(ClassicViewModel)
        case connect(ConnectViewModel)
        case drop(DropViewModel)

        var id: ObjectIdentifier {
            switch self {
            case .classic(let model): ObjectIdentifier(model)
            case .connect(let model): ObjectIdentifier(model)
            case .drop(let model): ObjectIdentifier(model)
            }
        }
    }

    var activeGame: ActiveGame?
    private(set) var savedGames: Set<GameID> = []
    private(set) var bestScores: [GameID: Int] = [:]

    private let environment: AppEnvironment

    init(environment: AppEnvironment) {
        self.environment = environment
        refresh()
    }

    /// Kaldığı yerden devam ettirilebilecek son oyun.
    var continueGame: GameID? {
        if let raw = environment.settings.lastPlayedGame, let id = GameID(rawValue: raw), savedGames.contains(id) {
            return id
        }
        return GameCatalog.all.map(\.id).first { savedGames.contains($0) }
    }

    func open(_ gameID: GameID, newGame: Bool) {
        let restartFirst = newGame && savedGames.contains(gameID)
        let env = environment
        switch gameID {
        case .classic:
            let model = ClassicViewModel(store: env.snapshots, records: env.records, observers: env.observers)
            if restartFirst { model.restart() }
            activeGame = .classic(model)
        case .connect:
            let model = ConnectViewModel(store: env.snapshots, records: env.records, observers: env.observers)
            if restartFirst { model.restart() }
            activeGame = .connect(model)
        case .drop:
            let model = DropViewModel(store: env.snapshots, records: env.records, observers: env.observers)
            if restartFirst { model.restart() }
            activeGame = .drop(model)
        }
        env.settings.lastPlayedGame = gameID.rawValue
    }

    func close() {
        activeGame = nil
    }

    func refresh() {
        let store = environment.snapshots
        var saved: Set<GameID> = []
        if ClassicViewModel.hasSavedGame(in: store) { saved.insert(.classic) }
        if ConnectViewModel.hasSavedGame(in: store) { saved.insert(.connect) }
        if DropViewModel.hasSavedGame(in: store) { saved.insert(.drop) }
        savedGames = saved
        bestScores = Dictionary(uniqueKeysWithValues: GameID.allCases.map {
            ($0, environment.records.summary(for: $0).bestScore)
        })
    }
}

/// Oyun modlarının vitrin bilgileri.
struct GameDescriptor: Identifiable {
    let id: GameID
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let systemImage: String
}

@MainActor
enum GameCatalog {
    static let all: [GameDescriptor] = [
        GameDescriptor(
            id: .classic, title: "Classic 2048",
            subtitle: "Swipe to slide and merge tiles.",
            systemImage: "square.grid.2x2.fill"
        ),
        GameDescriptor(
            id: .connect, title: "Connect 2248",
            subtitle: "Drag across matching numbers to merge them.",
            systemImage: "point.3.connected.trianglepath.dotted"
        ),
        GameDescriptor(
            id: .drop, title: "Drop Mode",
            subtitle: "Drop numbered blocks and merge matching ones.",
            systemImage: "circle.bottomhalf.filled"
        ),
    ]

    static func descriptor(for id: GameID) -> GameDescriptor {
        all.first { $0.id == id }!
    }
}
