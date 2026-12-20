import DesignSystem
import SwiftUI

/// Oyun ekranının üst çubuğu: menüye dönüş, başlık, duraklat.
public struct GameTopBar: View {
    let title: LocalizedStringKey
    let onMenu: () -> Void
    let onPause: () -> Void

    public init(title: LocalizedStringKey, onMenu: @escaping () -> Void, onPause: @escaping () -> Void) {
        self.title = title
        self.onMenu = onMenu
        self.onPause = onPause
    }

    public var body: some View {
        HStack {
            IconButton("Menu", systemImage: "chevron.left", action: onMenu)
                .accessibilityIdentifier("game.menu")
            Spacer()
            Text(title)
                .font(MergeFont.title)
                .foregroundStyle(MergeColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer()
            IconButton("Pause", systemImage: "pause.fill", action: onPause)
                .accessibilityIdentifier("game.pause")
        }
    }
}

/// Duraklatma kartı.
public struct PauseOverlay: View {
    let onResume: () -> Void
    let onRestart: () -> Void
    let onMenu: () -> Void

    public init(onResume: @escaping () -> Void, onRestart: @escaping () -> Void, onMenu: @escaping () -> Void) {
        self.onResume = onResume
        self.onRestart = onRestart
        self.onMenu = onMenu
    }

    public var body: some View {
        OverlayBackdrop {
            ModalCard {
                Text("Paused")
                    .font(MergeFont.title)
                    .foregroundStyle(MergeColor.textPrimary)
                PrimaryButton("Resume", systemImage: "play.fill", action: onResume)
                    .accessibilityIdentifier("pause.resume")
                PrimaryButton("New Game", systemImage: "arrow.counterclockwise", style: .secondary, action: onRestart)
                    .accessibilityIdentifier("pause.restart")
                PrimaryButton("Main Menu", systemImage: "house.fill", style: .secondary, action: onMenu)
                    .accessibilityIdentifier("pause.menu")
            }
        }
    }
}

/// Kazanma / kaybetme kartı.
public struct ResultOverlay: View {
    public enum Kind: Sendable { case won, gameOver }

    let kind: Kind
    let score: Int
    let best: Int
    let isNewBest: Bool
    let canUndo: Bool
    let onPrimary: () -> Void
    let onRestart: () -> Void
    let onUndo: () -> Void

    /// - Parameters:
    ///   - onPrimary: Kazanınca "Devam et", kaybedince "Yeni oyun".
    public init(
        kind: Kind,
        score: Int,
        best: Int,
        isNewBest: Bool,
        canUndo: Bool,
        onPrimary: @escaping () -> Void,
        onRestart: @escaping () -> Void,
        onUndo: @escaping () -> Void
    ) {
        self.kind = kind
        self.score = score
        self.best = best
        self.isNewBest = isNewBest
        self.canUndo = canUndo
        self.onPrimary = onPrimary
        self.onRestart = onRestart
        self.onUndo = onUndo
    }

    public var body: some View {
        OverlayBackdrop {
            ZStack {
                if kind == .won { ConfettiView() }
                ModalCard {
                    Image(systemName: kind == .won ? "trophy.fill" : "flag.checkered")
                        .font(.system(size: 40, weight: .bold))
                        .foregroundStyle(kind == .won ? MergeColor.accentSecondary : MergeColor.accent)
                        .symbolEffect(.bounce, value: kind)
                    Text(kind == .won ? LocalizedStringKey("You reached 2048!") : LocalizedStringKey("No moves left"))
                        .font(MergeFont.title)
                        .foregroundStyle(MergeColor.textPrimary)
                        .multilineTextAlignment(.center)
                    if isNewBest {
                        Text("New best score!")
                            .font(MergeFont.headline)
                            .foregroundStyle(MergeColor.accentSecondary)
                    }
                    HStack(spacing: Spacing.s) {
                        ScoreCard("Score", value: score)
                        ScoreCard("Best", value: best, highlighted: isNewBest)
                    }
                    switch kind {
                    case .won:
                        PrimaryButton("Keep Playing", systemImage: "play.fill", action: onPrimary)
                            .accessibilityIdentifier("result.keepPlaying")
                        PrimaryButton("New Game", systemImage: "arrow.counterclockwise", style: .secondary, action: onRestart)
                            .accessibilityIdentifier("result.restart")
                    case .gameOver:
                        PrimaryButton("New Game", systemImage: "arrow.counterclockwise", action: onPrimary)
                            .accessibilityIdentifier("result.restart")
                        if canUndo {
                            PrimaryButton("Undo Last Move", systemImage: "arrow.uturn.backward", style: .secondary, action: onUndo)
                                .accessibilityIdentifier("result.undo")
                        }
                    }
                }
            }
        }
    }
}

/// Modal arkasındaki karartma.
struct OverlayBackdrop<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()
                .accessibilityHidden(true)
            content
        }
        .transition(.opacity.combined(with: .scale(scale: 0.96)))
    }
}
