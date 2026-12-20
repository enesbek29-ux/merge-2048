import ClassicEngine
import DesignSystem
import SwiftUI

/// 4x4 oyun tahtası: boş hücre ızgarası + üstünde konumlandırılmış taşlar.
struct ClassicBoardView: View {
    let model: ClassicViewModel
    let metrics: LayoutMetrics

    var body: some View {
        let count = model.boardSize
        let spacing = metrics.cellSpacing(count: count)
        let cell = metrics.cellSide(count: count)

        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: Radius.board, style: .continuous)
                .fill(MergeColor.board)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.board, style: .continuous)
                        .strokeBorder(MergeColor.hairline)
                )
                .shadow(color: .black.opacity(0.35), radius: 24, y: 10)

            ForEach(0..<(count * count), id: \.self) { index in
                RoundedRectangle(cornerRadius: cell * 0.16, style: .continuous)
                    .fill(MergeColor.emptyCell.opacity(0.55))
                    .frame(width: cell, height: cell)
                    .offset(offset(row: index / count, column: index % count, cell: cell, spacing: spacing))
            }

            ForEach(model.tiles) { tile in
                TileView(tile: tile, side: cell)
                    .offset(offset(row: tile.position.row, column: tile.position.column, cell: cell, spacing: spacing))
                    .zIndex(tile.isConsumed ? 0 : 1)
                    .transition(tile.isNew
                        ? .asymmetric(
                            insertion: .scale(scale: 0.2)
                                .combined(with: .opacity)
                                .animation(.spring(response: 0.26, dampingFraction: 0.62).delay(ClassicViewModel.slideDuration * 0.8)),
                            removal: .identity)
                        : .identity)
            }
        }
        .frame(width: metrics.boardSide, height: metrics.boardSide)
    }

    private func offset(row: Int, column: Int, cell: CGFloat, spacing: CGFloat) -> CGSize {
        CGSize(
            width: spacing + CGFloat(column) * (cell + spacing),
            height: spacing + CGFloat(row) * (cell + spacing)
        )
    }
}
