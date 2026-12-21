#if canImport(GameKit) && canImport(UIKit)
import GameKit
import UIKit

/// GameKit ile giriş ve skor gönderimi.
@MainActor
public final class GameKitReporter: ScoreReporting {
    public init() {}

    public var isAuthenticated: Bool { GKLocalPlayer.local.isAuthenticated }

    /// Uygulama açılışında bir kez çağrılır. Giriş ekranı gerekirse en üstteki ekranın üzerinde açılır.
    /// Kullanıcı girişi reddederse oyun normal şekilde devam eder.
    public func authenticate(onChange: @escaping @MainActor () -> Void) {
        // GameKit bu bloğu ana iş parçacığında çağırır.
        GKLocalPlayer.local.authenticateHandler = { viewController, _ in
            MainActor.assumeIsolated {
                if let viewController {
                    Self.topViewController()?.present(viewController, animated: true)
                }
                onChange()
            }
        }
    }

    public func submit(score: Int, leaderboardID: String) async throws {
        try await GKLeaderboard.submitScore(
            score,
            context: 0,
            player: GKLocalPlayer.local,
            leaderboardIDs: [leaderboardID]
        )
    }

    static func topViewController() -> UIViewController? {
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
            ?? UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
        var top = scene?.windows.first { $0.isKeyWindow }?.rootViewController
        while let presented = top?.presentedViewController { top = presented }
        return top
    }
}
#endif
