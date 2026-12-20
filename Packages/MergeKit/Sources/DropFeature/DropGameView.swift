import DesignSystem
import DropEngine
import GameShell
import Persistence
import SwiftUI

/// Drop Mode oyun ekranı.
public struct DropGameView: View {
    @State private var model: DropViewModel
    @State private var confirmRestart = false
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let onExit: () -> Void

    public init(model: DropViewModel, onExit: @escaping () -> Void) {
        _model = State(initialValue: model)
        self.onExit = onExit
    }

    public var body: some View {
        GeometryReader { proxy in
            let metrics = LayoutMetrics(containerSize: proxy.size)
            let columnWidth = max(0, min(proxy.size.width - metrics.horizontalPadding * 2, 520))
            VStack(spacing: Spacing.s) {
                GameTopBar(title: "Drop Mode", onMenu: exit, onPause: { withAnimation(.snappy) { model.pause() } })

                HStack(spacing: Spacing.s) {
                    ScoreCard("Score", value: model.score)
                        .overlay(alignment: .top) { scoreGainBadge }
                        .accessibilityIdentifier("drop.score")
                    ScoreCard("Best", value: model.bestScore, highlighted: model.isNewBest)
                        .accessibilityIdentifier("drop.best")
                    NextPreview(value: model.nextValue)
                }

                GeometryReader { boardProxy in
                    let geometry = DropGeometry(config: model.config, fitting: boardProxy.size)
                    DropBoardView(model: model, geometry: geometry)
                        .overlay(alignment: .top) { chainBadge(geometry) }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(Text("Game board"))
                        .accessibilityValue(Text(verbatim: model.boardAccessibilityDescription))
                        .accessibilityHint(Text("Swipe up or down to aim, double-tap to drop the block."))
                        .accessibilityAdjustableAction { direction in
                            switch direction {
                            case .increment: model.nudgeAim(by: 1)
                            case .decrement: model.nudgeAim(by: -1)
                            @unknown default: break
                            }
                        }
                        .accessibilityAction { model.release() }
                        .accessibilityIdentifier("drop.board")
                }
                .layoutPriority(1)

                HStack(spacing: Spacing.m) {
                    IconButton("Undo", systemImage: "arrow.uturn.backward", isEnabled: model.canUndo) {
                        withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) { model.undo() }
                    }
                    .accessibilityIdentifier("drop.undo")
                    IconButton("New Game", systemImage: "arrow.counterclockwise") {
                        if model.hasStarted && !model.isGameOver {
                            confirmRestart = true
                        } else {
                            restart()
                        }
                    }
                    .accessibilityIdentifier("drop.restart")
                }
                .padding(.bottom, Spacing.xs)
            }
            .frame(width: columnWidth)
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
        .onAppear { model.startClock() }
        .onDisappear {
            model.stopClock()
            model.saveNow()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                model.startClock()
            } else {
                model.enterBackground()
                model.stopClock()
            }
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
    private func chainBadge(_ geometry: DropGeometry) -> some View {
        if model.chainLength >= 2 {
            Text("Chain ×\(model.chainLength)")
                .font(MergeFont.headline)
                .foregroundStyle(MergeColor.accentSecondary)
                .padding(.horizontal, Spacing.s)
                .padding(.vertical, Spacing.xxs)
                .background(MergeColor.surface.opacity(0.9), in: Capsule())
                .id(model.chainToken)
                .transition(reduceMotion ? .opacity : .scale(scale: 0.6).combined(with: .opacity))
                .padding(.top, geometry.length(model.config.dangerY) + Spacing.xs)
                .allowsHitTesting(false)
                .animation(.spring(response: 0.3, dampingFraction: 0.6), value: model.chainToken)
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

    private func restart() {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.25)) {
            model.restart()
        }
    }

    private func exit() {
        model.stopClock()
        model.saveNow()
        onExit()
    }
}

/// Sıradaki blok önizlemesi.
private struct NextPreview: View {
    let value: Int

    var body: some View {
        let style = TileStyle.forValue(value)
        VStack(spacing: 2) {
            Text("Next")
                .font(MergeFont.caption)
                .foregroundStyle(MergeColor.textSecondary)
            Text(verbatim: "\(value)")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(style.foreground)
                .frame(width: 30, height: 30)
                .background(style.gradient, in: Circle())
                .contentTransition(.numericText())
                .animation(.snappy, value: value)
        }
        .frame(minWidth: 64)
        .padding(.vertical, Spacing.xs)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Next"))
        .accessibilityValue(Text(verbatim: "\(value)"))
        .accessibilityIdentifier("drop.next")
    }
}

#if DEBUG
#Preview("Drop Mode") {
    DropGameView(
        model: DropViewModel(
            store: SnapshotStore(rootDirectory: FileManager.default.temporaryDirectory),
            records: InMemoryRecordStore(),
            engine: DropEngine(seed: 2048)
        ),
        onExit: {}
    )
}
#endif
