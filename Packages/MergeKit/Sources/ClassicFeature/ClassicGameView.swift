import ClassicEngine
import DesignSystem
import GameShell
import Persistence
import SwiftUI

/// Classic 2048 oyun ekranı.
public struct ClassicGameView: View {
    @State private var model: ClassicViewModel
    @State private var confirmRestart = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let onExit: () -> Void

    /// Bir kaydırmanın sayılması için gereken en kısa mesafe (pt).
    private static let swipeThreshold: CGFloat = 24

    public init(model: ClassicViewModel, onExit: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onExit = onExit
    }

    public var body: some View {
        GeometryReader { proxy in
            let metrics = LayoutMetrics(containerSize: proxy.size)
            VStack(spacing: Spacing.m) {
                GameTopBar(title: "Classic 2048", onMenu: exit, onPause: { withAnimation(.snappy) { model.pause() } })

                HStack(spacing: Spacing.s) {
                    ScoreCard("Score", value: model.score)
                        .overlay(alignment: .top) { scoreGainBadge }
                        .accessibilityIdentifier("classic.score")
                    ScoreCard("Best", value: model.bestScore, highlighted: model.isNewBest)
                        .accessibilityIdentifier("classic.best")
                }

                Spacer(minLength: 0)

                ClassicBoardView(model: model, metrics: metrics)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Game board"))
                    .accessibilityValue(Text(verbatim: model.boardAccessibilityDescription))
                    .accessibilityHint(Text("Use the actions to move tiles."))
                    .accessibilityAction(named: Text("Swipe up")) { swipe(.up) }
                    .accessibilityAction(named: Text("Swipe down")) { swipe(.down) }
                    .accessibilityAction(named: Text("Swipe left")) { swipe(.left) }
                    .accessibilityAction(named: Text("Swipe right")) { swipe(.right) }
                    .accessibilityIdentifier("classic.board")

                Spacer(minLength: 0)

                HStack(spacing: Spacing.m) {
                    IconButton("Undo", systemImage: "arrow.uturn.backward", isEnabled: model.canUndo) {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { model.undo() }
                    }
                    .accessibilityIdentifier("classic.undo")
                    IconButton("New Game", systemImage: "arrow.counterclockwise") {
                        if model.hasStarted && !model.isGameOver {
                            confirmRestart = true
                        } else {
                            restart()
                        }
                    }
                    .accessibilityIdentifier("classic.restart")
                }
                .padding(.bottom, Spacing.xs)
            }
            .frame(width: max(metrics.boardSide, 0))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, Spacing.xs)
            .contentShape(Rectangle())
            .gesture(swipeGesture)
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

    // MARK: - Parçalar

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
                kind: .won,
                score: model.score,
                best: model.bestScore,
                isNewBest: model.isNewBest,
                canUndo: model.canUndo,
                onPrimary: { model.keepPlaying() },
                onRestart: restart,
                onUndo: { model.undo() }
            )
        } else if model.isGameOver {
            ResultOverlay(
                kind: .gameOver,
                score: model.score,
                best: model.bestScore,
                isNewBest: model.isNewBest,
                canUndo: model.canUndo,
                onPrimary: restart,
                onRestart: restart,
                onUndo: { withAnimation(.snappy) { model.undo() } }
            )
        } else if model.isPaused {
            PauseOverlay(
                onResume: { model.resume() },
                onRestart: restart,
                onMenu: exit
            )
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard max(abs(dx), abs(dy)) >= Self.swipeThreshold else { return }
                if abs(dx) > abs(dy) {
                    swipe(dx > 0 ? .right : .left)
                } else {
                    swipe(dy > 0 ? .down : .up)
                }
            }
    }

    // MARK: - Eylemler

    private func swipe(_ direction: Direction) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: ClassicViewModel.slideDuration)) {
            model.swipe(direction)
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

#if DEBUG
#Preview("Classic 2048") {
    ClassicGameView(
        model: ClassicViewModel(
            store: SnapshotStore(rootDirectory: FileManager.default.temporaryDirectory),
            records: InMemoryRecordStore(),
            engine: ClassicEngine(seed: 2048)
        ),
        onExit: {}
    )
}
#endif
