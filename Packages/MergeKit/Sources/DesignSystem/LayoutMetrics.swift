import CoreGraphics

/// Ekran alanından yerleşim ölçülerini hesaplar.
///
/// Cihaz tipine (iPhone / iPad) bakılmaz; yalnızca o anki kullanılabilir boyut
/// kullanılır. Böylece iPad'de pencere yeniden boyutlandırma, Split View ve
/// Stage Manager otomatik olarak desteklenir.
public struct LayoutMetrics: Equatable, Sendable {
    public let containerSize: CGSize
    /// Kare oyun tahtasının kenar uzunluğu.
    public let boardSide: CGFloat
    /// İçerik sütununun genişliği (skor kartları, butonlar tahtayla hizalanır).
    public let contentWidth: CGFloat
    public let horizontalPadding: CGFloat
    /// Geniş alanda (iPad) biraz daha büyük kontroller.
    public let isRoomy: Bool

    /// Tahtanın en fazla büyüyebileceği boyut (iPad'de tahtanın aşırı büyümesini önler).
    public static let maxBoardSide: CGFloat = 560
    /// Tahtanın dikeyde kaplayabileceği en fazla oran (üstte skor, altta kontroller kalır).
    public static let maxBoardHeightRatio: CGFloat = 0.58

    public init(containerSize: CGSize) {
        self.containerSize = containerSize
        let padding: CGFloat = containerSize.width < 360 ? 12 : 20
        horizontalPadding = padding
        let byWidth = containerSize.width - padding * 2
        let byHeight = containerSize.height * Self.maxBoardHeightRatio
        boardSide = max(0, min(byWidth, byHeight, Self.maxBoardSide)).rounded(.down)
        contentWidth = boardSide
        isRoomy = min(containerSize.width, containerSize.height) >= 600
    }

    /// `count x count` tahtada hücreler arası boşluk.
    public func cellSpacing(count: Int) -> CGFloat {
        max(6, boardSide * 0.028)
    }

    /// `count x count` tahtada bir hücrenin kenarı.
    public func cellSide(count: Int) -> CGFloat {
        let spacing = cellSpacing(count: count)
        return (boardSide - spacing * CGFloat(count + 1)) / CGFloat(count)
    }
}
