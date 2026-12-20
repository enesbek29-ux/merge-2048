import ClassicFeature
import ConnectFeature
import DropFeature
import DesignSystem
import MergeCore
import SwiftUI

/// Geliştirme aşamaları için giriş ekranı: hazır olan modları açar.
///
/// Aşama 4'te yerini Home · Games · Statistics · Settings sekmelerine bırakır.
struct LauncherView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var activeGame: ActiveGame?
    @State private var savedGames: Set<GameID> = []
    @State private var bestScores: [GameID: Int] = [:]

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

    var body: some View {
        ZStack {
            MergeBackground()
            ScrollView {
                VStack(spacing: Spacing.l) {
                    VStack(spacing: Spacing.xs) {
                        Text(verbatim: "MERGE 2048")
                            .font(MergeFont.largeTitle)
                            .foregroundStyle(
                                LinearGradient(colors: [MergeColor.textPrimary, MergeColor.accent], startPoint: .top, endPoint: .bottom)
                            )
                        Text("Merge. Think. Reach Higher.")
                            .font(MergeFont.body)
                            .foregroundStyle(MergeColor.textSecondary)
                    }
                    .padding(.top, Spacing.xl)

                    ModeCard(
                        title: "Classic 2048",
                        subtitle: "Swipe to slide and merge tiles.",
                        systemImage: "square.grid.2x2.fill",
                        best: bestScores[.classic] ?? 0,
                        hasSave: savedGames.contains(.classic),
                        identifier: "classic",
                        onContinue: { open(.classic, newGame: false) },
                        onNewGame: { open(.classic, newGame: true) }
                    )
                    ModeCard(
                        title: "Connect 2248",
                        subtitle: "Drag across matching numbers to merge them.",
                        systemImage: "point.3.connected.trianglepath.dotted",
                        best: bestScores[.connect] ?? 0,
                        hasSave: savedGames.contains(.connect),
                        identifier: "connect",
                        onContinue: { open(.connect, newGame: false) },
                        onNewGame: { open(.connect, newGame: true) }
                    )
                    ModeCard(
                        title: "Drop Mode",
                        subtitle: "Drop numbered blocks and merge matching ones.",
                        systemImage: "circle.bottomhalf.filled",
                        best: bestScores[.drop] ?? 0,
                        hasSave: savedGames.contains(.drop),
                        identifier: "drop",
                        onContinue: { open(.drop, newGame: false) },
                        onNewGame: { open(.drop, newGame: true) }
                    )
                }
                .frame(maxWidth: 420)
                .padding(.horizontal, Spacing.l)
                .padding(.bottom, Spacing.xl)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear(perform: refresh)
        .fullScreenCover(item: $activeGame, onDismiss: refresh) { game in
            switch game {
            case .classic(let model):
                ClassicGameView(model: model) { activeGame = nil }
            case .connect(let model):
                ConnectGameView(model: model) { activeGame = nil }
            case .drop(let model):
                DropGameView(model: model) { activeGame = nil }
            }
        }
    }

    private func open(_ gameID: GameID, newGame: Bool) {
        let restartFirst = newGame && savedGames.contains(gameID)
        switch gameID {
        case .classic:
            let model = ClassicViewModel(store: environment.snapshots, records: environment.records)
            if restartFirst { model.restart() }
            activeGame = .classic(model)
        case .connect:
            let model = ConnectViewModel(store: environment.snapshots, records: environment.records)
            if restartFirst { model.restart() }
            activeGame = .connect(model)
        case .drop:
            let model = DropViewModel(store: environment.snapshots, records: environment.records)
            if restartFirst { model.restart() }
            activeGame = .drop(model)
        }
    }

    private func refresh() {
        var saved: Set<GameID> = []
        if ClassicViewModel.hasSavedGame(in: environment.snapshots) { saved.insert(.classic) }
        if ConnectViewModel.hasSavedGame(in: environment.snapshots) { saved.insert(.connect) }
        if DropViewModel.hasSavedGame(in: environment.snapshots) { saved.insert(.drop) }
        savedGames = saved
        bestScores = [
            .classic: environment.records.summary(for: .classic).bestScore,
            .connect: environment.records.summary(for: .connect).bestScore,
            .drop: environment.records.summary(for: .drop).bestScore,
        ]
    }
}

/// Giriş ekranındaki mod kartı.
private struct ModeCard: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let systemImage: String
    let best: Int
    let hasSave: Bool
    let identifier: String
    let onContinue: () -> Void
    let onNewGame: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            HStack(spacing: Spacing.s) {
                Image(systemName: systemImage)
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(MergeColor.accent)
                    .frame(width: 44, height: 44)
                    .background(MergeColor.accent.opacity(0.15), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(MergeFont.headline)
                        .foregroundStyle(MergeColor.textPrimary)
                    Text(subtitle)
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
                    .accessibilityIdentifier("launcher.\(identifier).continue")
            }
            PrimaryButton("New Game", systemImage: "plus", style: hasSave ? .secondary : .filled, action: onNewGame)
                .accessibilityIdentifier("launcher.\(identifier).newGame")
        }
        .padding(Spacing.m)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).strokeBorder(MergeColor.hairline))
    }
}
