import Foundation
import MergeCore
import Observation

/// Her mod için Game Center sıralama tablosunun kimliği.
///
/// Bu değerler App Store Connect'teki sıralama tablolarıyla birebir aynı olmalı.
public enum LeaderboardID {
    public static func id(for game: GameID) -> String {
        "merge2048.\(game.rawValue).best"
    }

    public static var all: [String] { GameID.allCases.map(id(for:)) }
}

/// Skoru dış servise ileten katman. Gerçek uygulamada GameKit, testlerde sahte uygulama kullanılır.
@MainActor
public protocol ScoreReporting: AnyObject {
    /// Oyuncu Game Center'a giriş yapmış mı?
    var isAuthenticated: Bool { get }
    func submit(score: Int, leaderboardID: String) async throws
}

/// Biten oyunların skorunu Game Center'a gönderen gözlemci.
///
/// - Yalnızca giriş yapılmışsa ve kullanıcı Ayarlar'da kapatmadıysa gönderir.
/// - Aynı oturumda aynı tabloya daha düşük skor göndermez (gereksiz ağ isteğini önler);
///   Game Center zaten her oyuncunun en iyi skorunu tutar.
/// - Gönderilemeyen en iyi skorlar bekletilir ve bir sonraki fırsatta yeniden denenir.
@MainActor
@Observable
public final class LeaderboardCenter: GameEventObserver {
    public private(set) var pending: [String: Int] = [:]
    public private(set) var submittedBest: [String: Int] = [:]

    private let reporter: any ScoreReporting
    private var isFlushing = false
    private let isEnabled: @MainActor () -> Bool

    public init(reporter: any ScoreReporting, isEnabled: @escaping @MainActor () -> Bool) {
        self.reporter = reporter
        self.isEnabled = isEnabled
    }

    public var isAuthenticated: Bool { reporter.isAuthenticated }

    public func gameEvents(_ events: [GameEvent], in game: GameID) {}

    public func gameFinished(_ summary: GameSummary) {
        guard summary.score > 0 else { return }
        let id = LeaderboardID.id(for: summary.gameID)
        guard summary.score > max(submittedBest[id] ?? 0, pending[id] ?? 0) else { return }
        pending[id] = summary.score
        Task { await flush() }
    }

    /// Bekleyen skorları göndermeyi dener. Girişten sonra da çağrılır.
    public func flush() async {
        guard isEnabled(), reporter.isAuthenticated, !isFlushing else { return }
        isFlushing = true
        defer { isFlushing = false }
        for (id, score) in pending {
            do {
                try await reporter.submit(score: score, leaderboardID: id)
                submittedBest[id] = max(submittedBest[id] ?? 0, score)
                if pending[id] == score { pending[id] = nil }
            } catch {
                // Ağ yoksa bekletilir; bir sonraki oyun sonunda ya da girişte yeniden denenir.
            }
        }
    }
}

/// Game Center'ın olmadığı ortamlar (UI testleri, Linux) için boş uygulama.
@MainActor
public final class OfflineReporter: ScoreReporting {
    public init() {}
    public var isAuthenticated: Bool { false }
    public func submit(score: Int, leaderboardID: String) async throws {}
}
