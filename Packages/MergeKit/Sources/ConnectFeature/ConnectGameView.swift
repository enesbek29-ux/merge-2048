import ConnectEngine
import DesignSystem
import GameShell
import Persistence
import SwiftUI

/// Connect 2248 oyun ekranı.
public struct ConnectGameView: View {
    @State private var model: ConnectViewModel
    @State private var confirmRestart = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let onExit: () -> Void

    public init(model: ConnectViewModel, onExit: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onExit = onExit
    }

    public var body: some View {
        GeometryReader { proxy in
            let metrics = LayoutMetrics(containerSize: proxy.size)
            VStack(spacing: Spacing.m) {
                GameTopBar(title: "Connect 2248", onMenu: exit, onPause: { withAnimation(.snappy) { model.pause() } })

                HStack(spacing: Spacing.s) {
                    ScoreCard("Score", value: model.score)
                        .overlay(alignment: .top) { scoreGainBadge }
                        .accessibilityIdentifier("connect.score")
                    ScoreCard("Best", value: model.bestScore, highlighted: model.isNewBest)
                        .accessibilityIdentifier("connect.best")
                }

                SelectionPreview(result: model.previewResult, points: model.previewPoints, length: model.selection.count)
                    .frame(height: 36)

                ConnectBoardView(model: model, metrics: metrics, onRelease: release)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Game board"))
                    .accessibilityValue(Text(verbatim: model.boardAccessibilityDescription))
                    .accessibilityHint(Text("Drag across matching neighbouring tiles to merge them."))
                    .accessibilityIdentifier("connect.board")

                Spacer(minLength: 0)

                HStack(spacing: Spacing.m) {
                    IconButton("Undo", systemImage: "arrow.uturn.backward", isEnabled: model.canUndo) {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { model.undo() }
                    }
                    .accessibilityIdentifier("connect.undo")
                    IconButton("New Game", systemImage: "arrow.counterclockwise") {
                        if model.hasStarted && !model.isGameOver {
                            confirmRestart = true
                        } else {
                            restart()
                        }
                    }
                    .accessibilityIdentifier("connect.restart")
                }
                .padding(.bottom, Spacing.xs)
            }
            .frame(width: max(metrics.boardSide, 0))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, Spacing.xs)
        }
        .background(MergeBackground())
        .overlay { overlays }
        .animation(.snappy(duration: 0.25), value: model.isPaused)
        .animation(.snappy(duration: 0.3), value: model.isGameOver)
        .animation(.snappy(duration: 0.3), value: model.showWinOverlay)
        .confirmationDialog("Start a new game?", isPresented: $confirmRestart, titleVisibility: .visible) {
            Button("New Game", role: .destructive) { restart() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your current game will be saved to statistics and a new one will start.")
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active { model.enterBackground() }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var scoreGainBadge: some View {
        if model.lastScoreGain > 0 && !reduceMotion {
            Text(verbatim: "+\(model.lastScoreGain)")
                .font(MergeFont.headline)
                .foregroundStyle(MergeColor.accentSecondary)
                .id(model.scoreGainToken)
                .transition(.asymmetric(
                    insertion: .opacity.combined(with: .offset(y: 8)),
                    removal: .opacity.combined(with: .offset(y: -24))
                ))
                .offset(y: -18)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private var overlays: some View {
        if model.showWinOverlay {
            ResultOverlay(
                kind: .won, score: model.score, best: model.bestScore, isNewBest: model.isNewBest,
                canUndo: model.canUndo,
                onPrimary: { model.keepPlaying() }, onRestart: restart, onUndo: { model.undo() }
            )
        } else if model.isGameOver {
            ResultOverlay(
                kind: .gameOver, score: model.score, best: model.bestScore, isNewBest: model.isNewBest,
                canUndo: model.canUndo,
                onPrimary: restart, onRestart: restart, onUndo: { withAnimation(.snappy) { model.undo() } }
            )
        } else if model.isPaused {
            PauseOverlay(onResume: { model.resume() }, onRestart: restart, onMenu: exit)
        }
    }

    private func release() {
        withAnimation(reduceMotion ? nil : .spring(response: 0.32, dampingFraction: 0.78)) {
            model.dragEnded()
        }
    }

    private func restart() {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
            model.restart()
        }
    }

    private func exit() {
        model.saveNow()
        onExit()
    }
}

/// Seçim sırasında oluşacak değeri ve puanı gösterir.
private struct SelectionPreview: View {
    let result: Int?
    let points: Int?
    let length: Int

    var body: some View {
        HStack(spacing: Spacing.xs) {
            if let result, let points {
                Image(systemName: "arrow.right")
                    .foregroundStyle(MergeColor.textSecondary)
                Text(verbatim: "\(result)")
                    .font(MergeFont.headline)
                    .foregroundStyle(TileStyle.forValue(result).foreground)
                    .padding(.horizontal, Spacing.s)
                    .padding(.vertical, Spacing.xxs)
                    .background(TileStyle.forValue(result).gradient, in: Capsule())
                Text(verbatim: "+\(points)")
                    .font(MergeFont.headline)
                    .foregroundStyle(MergeColor.accentSecondary)
                if length >= 3 {
                    Text("Chain ×\(length)")
                        .font(MergeFont.caption)
                        .foregroundStyle(MergeColor.textSecondary)
                }
            } else {
                Text("Connect matching numbers")
                    .font(MergeFont.caption)
                    .foregroundStyle(MergeColor.textSecondary)
            }
        }
        .animation(.snappy(duration: 0.15), value: result)
        .animation(.snappy(duration: 0.15), value: length)
        .accessibilityElement(children: .combine)
    }
}

#if DEBUG
#Preview("Connect 2248") {
    ConnectGameView(
        model: ConnectViewModel(
            store: SnapshotStore(rootDirectory: FileManager.default.temporaryDirectory),
            records: InMemoryRecordStore(),
            engine: ConnectEngine(seed: 2248)
        ),
        onExit: {}
    )
}
#endif
