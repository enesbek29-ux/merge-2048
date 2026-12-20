import DropEngine
import Foundation

/// Dünya birimleri (9 × 16) ile ekran noktaları arasındaki dönüşüm.
///
/// Oyun alanı verilen boyuta en-boy oranını koruyarak sığdırılır. Böylece fizik her
/// cihazda aynıdır; yalnızca çizim ölçeği değişir.
struct DropGeometry: Equatable, Sendable {
    let worldWidth: Double
    let worldHeight: Double
    /// 1 dünya birimi kaç nokta.
    let scale: CGFloat
    /// Çizilen oyun alanının boyutu.
    let size: CGSize

    init(config: DropConfig, fitting available: CGSize) {
        worldWidth = config.width
        worldHeight = config.height
        let byWidth = max(0, available.width) / CGFloat(config.width)
        let byHeight = max(0, available.height) / CGFloat(config.height)
        let scale = max(0, min(byWidth, byHeight))
        self.scale = scale
        size = CGSize(width: CGFloat(config.width) * scale, height: CGFloat(config.height) * scale)
    }

    func point(x: Double, y: Double) -> CGPoint {
        CGPoint(x: CGFloat(x) * scale, y: CGFloat(y) * scale)
    }

    func length(_ worldLength: Double) -> CGFloat {
        CGFloat(worldLength) * scale
    }

    /// Ekrandaki yatay konumu dünya birimine çevirir (alan dışı değerler sıkıştırılır).
    func worldX(fromScreen x: CGFloat) -> Double {
        guard scale > 0 else { return worldWidth / 2 }
        return min(max(Double(x / scale), 0), worldWidth)
    }
}
