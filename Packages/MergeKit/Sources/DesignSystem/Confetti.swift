import SwiftUI

/// Başarı ekranı için hafif konfeti. `TimelineView` ile çizilir; yalnızca görünürken çalışır.
/// "Hareketi Azalt" açıksa hiç çizilmez.
public struct ConfettiView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    private let pieces: [Piece]

    struct Piece {
        let x: Double
        let delay: Double
        let speed: Double
        let drift: Double
        let spin: Double
        let size: Double
        let color: Color
    }

    public init(count: Int = 70) {
        var generator = SystemRandomNumberGenerator()
        let colors = [MergeColor.accent, MergeColor.accentSecondary, Color(hex: 0xF43F5E), Color(hex: 0x22D3EE), MergeColor.textPrimary]
        pieces = (0..<count).map { _ in
            Piece(
                x: Double.random(in: 0...1, using: &generator),
                delay: Double.random(in: 0...0.6, using: &generator),
                speed: Double.random(in: 0.35...0.7, using: &generator),
                drift: Double.random(in: -40...40, using: &generator),
                spin: Double.random(in: 2...7, using: &generator),
                size: Double.random(in: 6...11, using: &generator),
                color: colors.randomElement(using: &generator) ?? MergeColor.accent
            )
        }
    }

    public var body: some View {
        if reduceMotion {
            EmptyView()
        } else {
            TimelineView(.animation) { timeline in
                Canvas { context, size in
                    let elapsed = timeline.date.timeIntervalSince(start)
                    for piece in pieces {
                        let t = elapsed - piece.delay
                        guard t > 0 else { continue }
                        let y = -20 + t * piece.speed * size.height
                        guard y < size.height + 20 else { continue }
                        let x = piece.x * size.width + sin(t * 3) * piece.drift
                        var copy = context
                        copy.translateBy(x: x, y: y)
                        copy.rotate(by: .radians(t * piece.spin))
                        let rect = CGRect(x: -piece.size / 2, y: -piece.size / 4, width: piece.size, height: piece.size / 2)
                        copy.fill(Path(roundedRect: rect, cornerRadius: 1.5), with: .color(piece.color))
                    }
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
