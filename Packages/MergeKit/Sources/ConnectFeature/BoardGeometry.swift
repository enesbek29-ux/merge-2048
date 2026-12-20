import ConnectEngine
import Foundation

/// Tahta koordinatları ile hücreler arasındaki dönüşüm. Saf geometri; test edilebilir.
public struct BoardGeometry: Equatable, Sendable {
    public let count: Int
    public let side: CGFloat
    public let spacing: CGFloat

    /// Bir dokunuşun hücreye sayılması için merkezden en fazla uzaklık (hücre kenarına oranla).
    /// 0,5'ten küçük tutulur: çapraz geçişte parmak köşeye yakın geçerken yandaki hücre yanlışlıkla seçilmez.
    public static let hitRadiusRatio: CGFloat = 0.42

    public init(count: Int, side: CGFloat, spacing: CGFloat) {
        self.count = count
        self.side = side
        self.spacing = spacing
    }

    public var cellSide: CGFloat {
        (side - spacing * CGFloat(count + 1)) / CGFloat(count)
    }

    public var step: CGFloat { cellSide + spacing }

    public func center(of cell: Cell) -> CGPoint {
        CGPoint(
            x: spacing + CGFloat(cell.column) * step + cellSide / 2,
            y: spacing + CGFloat(cell.row) * step + cellSide / 2
        )
    }

    /// Noktanın altındaki hücre; hücre merkezine yeterince yakın değilse `nil`.
    public func cell(at point: CGPoint) -> Cell? {
        let column = Int(((point.x - spacing / 2) / step).rounded(.down))
        let row = Int(((point.y - spacing / 2) / step).rounded(.down))
        guard (0..<count).contains(row), (0..<count).contains(column) else { return nil }
        let cell = Cell(row: row, column: column)
        let c = center(of: cell)
        let distance = hypot(point.x - c.x, point.y - c.y)
        return distance <= cellSide * Self.hitRadiusRatio ? cell : nil
    }

    /// İki dokunma noktası arasındaki hücreler, sırasıyla. Hızlı sürüklemede
    /// aradaki hücrelerin atlanmaması için yol küçük adımlarla örneklenir.
    public func cells(from start: CGPoint, to end: CGPoint) -> [Cell] {
        let distance = hypot(end.x - start.x, end.y - start.y)
        let samples = max(1, Int((distance / (cellSide / 5)).rounded(.up)))
        var result: [Cell] = []
        for i in 1...samples {
            let t = CGFloat(i) / CGFloat(samples)
            let point = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
            if let cell = cell(at: point), cell != result.last {
                result.append(cell)
            }
        }
        return result
    }
}
