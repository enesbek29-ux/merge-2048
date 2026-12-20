import ConnectEngine
import DesignSystem
import SwiftUI

/// 5x5 Connect tahtası: taşlar, parmağı izleyen bağlantı çizgisi ve sürükleme hareketi.
struct ConnectBoardView: View {
    let model: ConnectViewModel
    let metrics: LayoutMetrics
    let onRelease: () -> Void

    @State private var lastPoint: CGPoint?
    @State private var fingerPoint: CGPoint?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let geometry = BoardGeometry(
            count: model.boardSize,
            side: metrics.boardSide,
            spacing: metrics.cellSpacing(count: model.boardSize)
        )
        let cell = geometry.cellSide
        let selectionValue = model.selectionValue

        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: Radius.board, style: .continuous)
                .fill(MergeColor.board)
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.board, style: .continuous)
                        .strokeBorder(MergeColor.hairline)
                )
                .shadow(color: .black.opacity(0.35), radius: 24, y: 10)

            ForEach(model.tiles) { tile in
                let selected = model.isSelected(tile.cell) && !tile.isConsumed
                ConnectTileView(
                    tile: tile,
                    side: cell,
                    isSelected: selected,
                    isDimmed: selectionValue != nil && tile.value != selectionValue && !tile.isConsumed
                )
                .position(geometry.center(of: tile.cell))
                .opacity(tile.isConsumed ? 0 : 1)
                .zIndex(tile.isConsumed ? 0 : 1)
                .transition(tile.isNew
                    ? .asymmetric(
                        insertion: .offset(y: -CGFloat(tile.dropRows) * geometry.step - cell * 0.5)
                            .combined(with: .opacity),
                        removal: .identity)
                    : .identity)
            }

            PathOverlay(
                points: model.selection.map { geometry.center(of: $0) },
                finger: fingerPoint,
                value: selectionValue ?? 2,
                lineWidth: cell * 0.16
            )
            .allowsHitTesting(false)
            .zIndex(2)
        }
        .frame(width: metrics.boardSide, height: metrics.boardSide)
        .contentShape(Rectangle())
        .gesture(dragGesture(geometry))
        .keyframeAnimator(initialValue: CGFloat(0), trigger: model.rejectToken) { content, x in
            content.offset(x: x)
        } keyframes: { _ in
            LinearKeyframe(-shakeAmplitude, duration: 0.05)
            LinearKeyframe(shakeAmplitude, duration: 0.08)
            LinearKeyframe(-shakeAmplitude * 0.6, duration: 0.07)
            LinearKeyframe(0, duration: 0.06)
        }
    }

    /// Geçersiz bırakmada sallanma genliği; "Hareketi Azalt" açıksa sallanmaz.
    private var shakeAmplitude: CGFloat { reduceMotion ? 0 : 8 }

    private func dragGesture(_ geometry: BoardGeometry) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                let point = value.location
                let cells: [Cell]
                if let lastPoint {
                    cells = geometry.cells(from: lastPoint, to: point)
                } else {
                    cells = geometry.cell(at: point).map { [$0] } ?? []
                }
                for cell in cells {
                    model.dragEntered(cell)
                }
                lastPoint = point
                fingerPoint = model.selection.isEmpty ? nil : point
            }
            .onEnded { _ in
                lastPoint = nil
                fingerPoint = nil
                onRelease()
            }
    }
}

/// Seçili taşların merkezlerinden parmağa uzanan bağlantı çizgisi.
private struct PathOverlay: View {
    let points: [CGPoint]
    let finger: CGPoint?
    let value: Int
    let lineWidth: CGFloat

    var body: some View {
        Canvas { context, _ in
            guard let first = points.first else { return }
            var path = Path()
            path.move(to: first)
            for point in points.dropFirst() {
                path.addLine(to: point)
            }
            if let finger {
                path.addLine(to: finger)
            }
            let style = TileStyle.forValue(value)
            context.stroke(
                path,
                with: .color(style.top.opacity(0.35)),
                style: StrokeStyle(lineWidth: lineWidth * 1.9, lineCap: .round, lineJoin: .round)
            )
            context.stroke(
                path,
                with: .color(.white.opacity(0.9)),
                style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
            )
            for point in points {
                let dot = CGRect(x: point.x - lineWidth, y: point.y - lineWidth, width: lineWidth * 2, height: lineWidth * 2)
                context.fill(Path(ellipseIn: dot), with: .color(.white))
            }
        }
    }
}
