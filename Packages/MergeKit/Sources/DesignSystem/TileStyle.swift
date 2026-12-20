import SwiftUI

/// Taş renk rampası: küçük değerlerde sakin lacivert-mor, büyüdükçe mor → pembe → amber.
/// Eski nesil 2048'lerin bej tonlarından bilinçli olarak uzak durur.
public struct TileStyle: Sendable {
    public let top: Color
    public let bottom: Color
    public let foreground: Color
    /// Yüksek değerlerde hafif parıltı.
    public let glow: Double

    public var gradient: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    public static func forValue(_ value: Int) -> TileStyle {
        switch value {
        case ..<3: return .init(0x3B4A6B, 0x34425F, light: true, glow: 0)
        case 4: return .init(0x46557D, 0x3D4B6F, light: true, glow: 0)
        case 8: return .init(0x5B5BD6, 0x4F4FC4, light: true, glow: 0)
        case 16: return .init(0x6D5BEA, 0x5E4BD8, light: true, glow: 0)
        case 32: return .init(0x8B5CF6, 0x7746E8, light: true, glow: 0.1)
        case 64: return .init(0xA855F7, 0x9333EA, light: true, glow: 0.15)
        case 128: return .init(0xC026D3, 0xA21CAF, light: true, glow: 0.25)
        case 256: return .init(0xDB2777, 0xBE185D, light: true, glow: 0.3)
        case 512: return .init(0xF43F5E, 0xE11D48, light: true, glow: 0.35)
        case 1024: return .init(0xF97316, 0xEA580C, light: true, glow: 0.45)
        case 2048: return .init(0xFBBF24, 0xF59E0B, light: false, glow: 0.6)
        default: return .init(0xFDE68A, 0xF59E0B, light: false, glow: 0.7)
        }
    }

    private init(_ top: UInt32, _ bottom: UInt32, light: Bool, glow: Double) {
        self.top = Color(hex: top)
        self.bottom = Color(hex: bottom)
        self.foreground = light ? MergeColor.textPrimary : Color(hex: 0x1F1300)
        self.glow = glow
    }
}
