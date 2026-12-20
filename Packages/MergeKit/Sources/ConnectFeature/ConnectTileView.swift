import DesignSystem
import SwiftUI

/// Yuvarlak Connect taşı. Seçiliyken büyür ve parlak bir halka alır.
struct ConnectTileView: View {
    let tile: ConnectTileItem
    let side: CGFloat
    let isSelected: Bool
    let isDimmed: Bool

    var body: some View {
        let style = TileStyle.forValue(tile.value)
        Circle()
            .fill(style.gradient)
            .overlay(Circle().strokeBorder(Color.white.opacity(isSelected ? 0.9 : 0.12), lineWidth: isSelected ? 3 : 1))
            .overlay(
                Text(verbatim: "\(tile.value)")
                    .font(MergeFont.tile(value: tile.value, side: side * 0.92))
                    .foregroundStyle(style.foreground)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(side * 0.1)
            )
            .shadow(color: style.bottom.opacity(isSelected ? 0.8 : style.glow), radius: side * (isSelected ? 0.25 : 0.15))
            .frame(width: side, height: side)
            .scaleEffect(isSelected ? 1.08 : 1)
            .opacity(isDimmed ? 0.45 : 1)
            .animation(.spring(response: 0.22, dampingFraction: 0.7), value: isSelected)
            .animation(.easeOut(duration: 0.15), value: isDimmed)
            .keyframeAnimator(initialValue: 1.0, trigger: tile.mergePulse) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                LinearKeyframe(1.0, duration: ConnectViewModel.collapseDuration * 0.8)
                SpringKeyframe(1.22, duration: 0.1)
                SpringKeyframe(1.0, duration: 0.18)
            }
            .accessibilityHidden(true)
    }
}
