import DesignSystem
import Leaderboards
import MergeCore
import Progression
import SwiftUI

/// Ana sayfa: günlük hedef, kaldığın yerden devam, hızlı başlat, başarımlar.
struct HomeView: View {
    let launcher: GameLauncher
    let showStatistics: () -> Void

    @Environment(AppEnvironment.self) private var environment
    @State private var showingLeaderboards = false
    @State private var showingSignInHint = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.m) {
                    header
                    DailyGoalCard(goal: environment.dailyGoal)
                    if let id = launcher.continueGame {
                        ContinueCard(game: GameCatalog.descriptor(for: id)) {
                            launcher.open(id, newGame: false)
                        }
                    }
                    quickPlay
                    achievementsRow
                    if environment.settings.gameCenterEnabled {
                        leaderboardsRow
                    }
                }
                .frame(maxWidth: 520)
                .padding(.horizontal, Spacing.m)
                .padding(.bottom, Spacing.xl)
                .frame(maxWidth: .infinity)
            }
            .background(MergeBackground())
            .toolbar(.hidden, for: .navigationBar)
            .fullScreenCover(isPresented: $showingLeaderboards) {
                LeaderboardView { showingLeaderboards = false }
                    .ignoresSafeArea()
            }
            .alert("Sign in to Game Center", isPresented: $showingSignInHint) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Open the Settings app, tap Game Center and sign in with your Apple Account. Your best scores will then appear on the leaderboards.")
            }
        }
    }

    private var header: some View {
        VStack(spacing: Spacing.xs) {
            Text(verbatim: "MERGE 2048")
                .font(MergeFont.largeTitle)
                .foregroundStyle(
                    LinearGradient(colors: [MergeColor.textPrimary, MergeColor.accent], startPoint: .top, endPoint: .bottom)
                )
                .accessibilityAddTraits(.isHeader)
            Text("Merge. Think. Reach Higher.")
                .font(MergeFont.body)
                .foregroundStyle(MergeColor.textSecondary)
        }
        .padding(.top, Spacing.l)
    }

    private var quickPlay: some View {
        VStack(alignment: .leading, spacing: Spacing.s) {
            Text("Quick Play")
                .font(MergeFont.headline)
                .foregroundStyle(MergeColor.textPrimary)
            HStack(spacing: Spacing.s) {
                ForEach(GameCatalog.all) { game in
                    Button {
                        launcher.open(game.id, newGame: !launcher.savedGames.contains(game.id))
                    } label: {
                        VStack(spacing: Spacing.xs) {
                            ModeIcon(systemImage: game.systemImage, size: 40)
                            Text(game.title)
                                .font(MergeFont.caption)
                                .foregroundStyle(MergeColor.textPrimary)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                        }
                        .frame(maxWidth: .infinity, minHeight: 96)
                        .padding(.vertical, Spacing.xs)
                        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityIdentifier("home.play.\(game.id.rawValue)")
                }
            }
        }
    }

    private var achievementsRow: some View {
        let center = environment.achievements
        return Button(action: showStatistics) {
            HStack(spacing: Spacing.s) {
                Image(systemName: "trophy.fill")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(MergeColor.accentSecondary)
                    .frame(width: 40, height: 40)
                    .background(MergeColor.accentSecondary.opacity(0.15), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Achievements")
                        .font(MergeFont.headline)
                        .foregroundStyle(MergeColor.textPrimary)
                    Text("\(center.unlockedCount) of \(center.totalCount) unlocked")
                        .font(MergeFont.caption)
                        .foregroundStyle(MergeColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(MergeColor.textSecondary)
            }
            .padding(Spacing.m)
            .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("home.achievements")
    }
}

extension HomeView {
    /// Game Center sıralamaları. Girişli değilse nasıl giriş yapılacağını anlatır.
    var leaderboardsRow: some View {
        Button {
            if environment.isGameCenterReady {
                showingLeaderboards = true
            } else {
                showingSignInHint = true
            }
        } label: {
            HStack(spacing: Spacing.s) {
                Image(systemName: "list.number")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(MergeColor.accent)
                    .frame(width: 40, height: 40)
                    .background(MergeColor.accent.opacity(0.15), in: Circle())
                VStack(alignment: .leading, spacing: 2) {
                    Text("Leaderboards")
                        .font(MergeFont.headline)
                        .foregroundStyle(MergeColor.textPrimary)
                    Text(environment.isGameCenterReady
                         ? "Compare your best scores worldwide"
                         : "Sign in to Game Center to compete")
                        .font(MergeFont.caption)
                        .foregroundStyle(MergeColor.textSecondary)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(MergeColor.textSecondary)
            }
            .padding(Spacing.m)
            .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("home.leaderboards")
    }
}

/// Günlük hedef kartı: halka, bugünkü puan, seri.
private struct DailyGoalCard: View {
    let goal: DailyGoalTracker

    var body: some View {
        let today = goal.today
        HStack(spacing: Spacing.m) {
            ZStack {
                Circle()
                    .stroke(MergeColor.board, lineWidth: 10)
                Circle()
                    .trim(from: 0, to: goal.todayFraction)
                    .stroke(
                        AngularGradient(colors: [MergeColor.accent, MergeColor.accentSecondary], center: .center),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                Image(systemName: goal.isTodayComplete ? "checkmark" : "flame.fill")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(goal.isTodayComplete ? MergeColor.accentSecondary : MergeColor.textPrimary)
            }
            .frame(width: 72, height: 72)
            .animation(.snappy, value: goal.todayFraction)

            VStack(alignment: .leading, spacing: Spacing.xxs) {
                Text("Daily Goal")
                    .font(MergeFont.headline)
                    .foregroundStyle(MergeColor.textPrimary)
                Text("\(today.score.formatted()) / \(goal.target.formatted()) points")
                    .font(MergeFont.body.monospacedDigit())
                    .foregroundStyle(MergeColor.textSecondary)
                HStack(spacing: Spacing.xxs) {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(MergeColor.accentSecondary)
                    Text("\(goal.streak) day streak")
                        .foregroundStyle(MergeColor.textSecondary)
                }
                .font(MergeFont.caption)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.m)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(MergeColor.hairline))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.dailyGoal")
    }
}

/// Kaldığın yerden devam kartı.
private struct ContinueCard: View {
    let game: GameDescriptor
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.s) {
                ModeIcon(systemImage: game.systemImage, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Continue")
                        .font(MergeFont.caption)
                        .foregroundStyle(MergeColor.textSecondary)
                    Text(game.title)
                        .font(MergeFont.headline)
                        .foregroundStyle(MergeColor.textPrimary)
                }
                Spacer()
                Image(systemName: "play.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(MergeColor.onAccent)
                    .frame(width: 40, height: 40)
                    .background(MergeColor.accent, in: Circle())
            }
            .padding(Spacing.m)
            .background(
                LinearGradient(colors: [MergeColor.accent.opacity(0.28), MergeColor.surface], startPoint: .leading, endPoint: .trailing),
                in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
            )
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityIdentifier("home.continue")
    }
}
