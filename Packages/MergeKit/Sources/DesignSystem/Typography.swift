import SwiftUI

/// Tipografi ölçeği. Yuvarlatılmış sistem fontu sayılarda premium ve okunaklı durur;
/// Dynamic Type ile ölçeklenir.
public enum MergeFont {
    public static let largeTitle = Font.system(.largeTitle, design: .rounded).weight(.heavy)
    public static let title = Font.system(.title2, design: .rounded).weight(.bold)
    public static let headline = Font.system(.headline, design: .rounded).weight(.semibold)
    public static let body = Font.system(.body, design: .rounded)
    public static let caption = Font.system(.caption, design: .rounded).weight(.semibold)
    /// Skor kartındaki büyük sayı.
    public static let scoreValue = Font.system(.title3, design: .rounded).weight(.bold).monospacedDigit()

    /// Taş üzerindeki sayı: taş boyutuna ve basamak sayısına göre ölçeklenir.
    public static func tile(value: Int, side: CGFloat) -> Font {
        let digits = String(value).count
        let ratio: CGFloat
        switch digits {
        case 0...2: ratio = 0.46
        case 3: ratio = 0.38
        case 4: ratio = 0.30
        default: ratio = 0.24
        }
        return .system(size: max(10, side * ratio), weight: .heavy, design: .rounded)
    }
}

/// Boşluk ölçeği (4 pt tabanlı).
public enum Spacing {
    public static let xxs: CGFloat = 4
    public static let xs: CGFloat = 8
    public static let s: CGFloat = 12
    public static let m: CGFloat = 16
    public static let l: CGFloat = 24
    public static let xl: CGFloat = 32
}

/// Köşe yarıçapları.
public enum Radius {
    public static let card: CGFloat = 18
    public static let button: CGFloat = 14
    public static let board: CGFloat = 22
}
