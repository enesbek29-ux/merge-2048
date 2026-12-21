import Foundation
import Leaderboards
import MergeCore
import Testing

@MainActor
final class FakeReporter: ScoreReporting {
    var isAuthenticated = true
    var shouldFail = false
    var submitted: [(Int, String)] = []

    func submit(score: Int, leaderboardID: String) async throws {
        if shouldFail { throw URLError(.notConnectedToInternet) }
        submitted.append((score, leaderboardID))
    }
}

@MainActor
struct LeaderboardCenterTests {
    private func summary(_ game: GameID, _ score: Int) -> GameSummary {
        GameSummary(gameID: game, startedAt: .now, endedAt: .now, score: score,
                    highestTile: 2048, mergeCount: 1, moveCount: 1, won: false)
    }

    @Test func idsAreStablePerMode() {
        #expect(LeaderboardID.id(for: .classic) == "merge2048.classic.best")
        #expect(LeaderboardID.id(for: .connect) == "merge2048.connect.best")
        #expect(LeaderboardID.id(for: .drop) == "merge2048.drop.best")
        #expect(Set(LeaderboardID.all).count == 3)
    }

    @Test func submitsBestScoreToMatchingBoard() async {
        let reporter = FakeReporter()
        let center = LeaderboardCenter(reporter: reporter, isEnabled: { true })
        center.gameFinished(summary(.connect, 1200))
        await center.flush()
        #expect(reporter.submitted.count == 1)
        #expect(reporter.submitted.first?.0 == 1200)
        #expect(reporter.submitted.first?.1 == "merge2048.connect.best")
        #expect(center.pending.isEmpty)
    }

    @Test func skipsLowerAndZeroScores() async {
        let reporter = FakeReporter()
        let center = LeaderboardCenter(reporter: reporter, isEnabled: { true })
        center.gameFinished(summary(.classic, 500))
        await center.flush()
        center.gameFinished(summary(.classic, 300))
        center.gameFinished(summary(.classic, 0))
        await center.flush()
        #expect(reporter.submitted.map(\.0) == [500])
    }

    @Test func keepsPendingWhenOfflineOrSignedOut() async {
        let reporter = FakeReporter()
        reporter.isAuthenticated = false
        let center = LeaderboardCenter(reporter: reporter, isEnabled: { true })
        center.gameFinished(summary(.drop, 800))
        await center.flush()
        let waiting = center.pending["merge2048.drop.best"]
        #expect(waiting == 800)

        reporter.isAuthenticated = true
        reporter.shouldFail = true
        await center.flush()
        #expect(center.pending["merge2048.drop.best"] == 800)

        reporter.shouldFail = false
        await center.flush()
        #expect(reporter.submitted.map(\.0) == [800])
        #expect(center.pending.isEmpty)
    }

    @Test func respectsSettingsSwitch() async {
        let reporter = FakeReporter()
        var enabled = false
        let center = LeaderboardCenter(reporter: reporter, isEnabled: { enabled })
        center.gameFinished(summary(.classic, 900))
        await center.flush()
        #expect(reporter.submitted.isEmpty)
        enabled = true
        await center.flush()
        #expect(reporter.submitted.count == 1)
    }
}
