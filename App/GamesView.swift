import DesignSystem
import MergeCore
import SwiftUI

/// Oyunlar sekmesi: her mod için kart, en iyi skor, devam et / yeni oyun.
struct GamesView: View {
    let launcher: GameLauncher

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.m) {
                    ForEach(GameCatalog.all) { game in
                        ModeCard(
                            game: game,
                            best: launcher.bestScores[game.id] ?? 0,
                            hasSave: launcher.savedGames.contains(game.id),
                            onContinue: { launcher.open(game.id, newGame: false) },
                            onNewGame: { launcher.open(game.id, newGame: true) }
                        )
                    }
                }
                .frame(maxWidth: 520)
                .padding(.horizontal, Spacing.m)
                .padding(.bottom, Spacing.xl)
                .frame(maxWidth: .infinity)
            }
            .background(MergeBackground())
            .navigationTitle(Text("Games"))
            .mergeNavigationChrome()
        }
    }
}

/// Mod kartı.
struct ModeCard: View {
    let game: GameDescriptor
    let best: Int
    let hasSave: Bool
    let onContinue: () -> Void
    let onNewGame: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.s) {
                ModeIcon(systemImage: game.systemImage, size: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Text(game.title)
                        .font(MergeFont.headline)
                        .foregroundStyle(MergeColor.textPrimary)
                    Text(game.subtitle)
                        .font(MergeFont.caption)
                        .foregroundStyle(MergeColor.textSecondary)
                }
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Best")
                        .font(MergeFont.caption)
                        .foregroundStyle(MergeColor.textSecondary)
                    Text(best, format: .number)
                        .font(MergeFont.headline.monospacedDigit())
                        .foregroundStyle(MergeColor.accentSecondary)
                }
            }
            if hasSave {
                PrimaryButton("Continue Game", systemImage: "play.fill", action: onContinue)
                    .accessibilityIdentifier("launcher.\(game.id.rawValue).continue")
            }
            PrimaryButton("New Game", systemImage: "plus", style: hasSave ? .secondary : .filled, action: onNewGame)
                .accessibilityIdentifier("launcher.\(game.id.rawValue).newGame")
        }
        .padding(Spacing.m)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(MergeColor.hairline))
    }
}

/// Mod simgesi (mor zemin üzerinde SF Symbol).
struct ModeIcon: View {
    let systemImage: String
    let size: CGFloat

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(MergeColor.accent)
            .frame(width: size, height: size)
            .background(MergeColor.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
