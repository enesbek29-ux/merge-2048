#if canImport(GameKit) && canImport(UIKit)
import GameKit
import SwiftUI

/// Game Center sıralama ekranı (SwiftUI sarmalayıcısı).
public struct LeaderboardView: UIViewControllerRepresentable {
    let leaderboardID: String?
    let dismiss: () -> Void

    /// `leaderboardID` nil ise tüm sıralama tabloları listelenir.
    public init(leaderboardID: String? = nil, dismiss: @escaping () -> Void) {
        self.leaderboardID = leaderboardID
        self.dismiss = dismiss
    }

    public func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    public func makeUIViewController(context: Context) -> GKGameCenterViewController {
        let controller = leaderboardID.map {
            GKGameCenterViewController(leaderboardID: $0, playerScope: .global, timeScope: .allTime)
        } ?? GKGameCenterViewController(state: .leaderboards)
        controller.gameCenterDelegate = context.coordinator
        return controller
    }

    public func updateUIViewController(_ controller: GKGameCenterViewController, context: Context) {}

    @MainActor
    public final class Coordinator: NSObject, @preconcurrency GKGameCenterControllerDelegate {
        let dismiss: () -> Void
        init(dismiss: @escaping () -> Void) { self.dismiss = dismiss }

        public func gameCenterViewControllerDidFinish(_ gameCenterViewController: GKGameCenterViewController) {
            dismiss()
        }
    }
}
#endif
