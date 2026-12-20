import DesignSystem
import SwiftUI

/// Tek bir sayı taşı.
struct TileView: View {
    let tile: TileItem
    let side: CGFloat

    var body: some View {
        let style = TileStyle.forValue(tile.value)
        RoundedRectangle(cornerRadius: side * 0.16, style: .continuous)
            .fill(style.gradient)
            .overlay(
                RoundedRectangle(cornerRadius: side * 0.16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
            .overlay(
                Text(verbatim: "\(tile.value)")
                    .font(MergeFont.tile(value: tile.value, side: side))
                    .foregroundStyle(style.foreground)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                    .padding(side * 0.06)
            )
            .shadow(color: style.bottom.opacity(style.glow), radius: side * 0.18)
            .shadow(color: .black.opacity(0.25), radius: 3, y: 2)
            .frame(width: side, height: side)
            .keyframeAnimator(initialValue: 1.0, trigger: tile.mergePulse) { content, scale in
                content.scaleEffect(scale)
            } keyframes: { _ in
                // Kayma bitene kadar bekle, sonra kısa bir "pop".
                LinearKeyframe(1.0, duration: ClassicViewModel.slideDuration)
                SpringKeyframe(1.16, duration: 0.09)
                SpringKeyframe(1.0, duration: 0.16)
            }
            .accessibilityHidden(true)
    }
}
