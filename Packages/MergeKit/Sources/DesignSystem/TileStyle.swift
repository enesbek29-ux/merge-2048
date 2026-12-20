import SwiftUI

/// Taş renk rampası. İki tema için ayrı rampa:
///  • Sıcak (açık): kum → şeftali → kiremit → hardal → böğürtlen → erik → derin petrol.
///  • Koyu: lacivert → mor → pembe → amber.
/// Değer büyüdükçe renk belirgin biçimde değişir; yan yana iki değer karışmaz.
public struct TileStyle: Sendable {
    public let top: Color
    public let bottom: Color
    public let foreground: Color
    /// Yüksek değerlerde hafif parıltı.
    public let glow: Double

    public var gradient: LinearGradient {
        LinearGradient(colors: [top, bottom], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    private struct Entry {
        let top: UInt32, bottom: UInt32, darkText: Bool
    }

    // (sıcak, koyu, parıltı)
    private static func entries(_ value: Int) -> (warm: Entry, dark: Entry, glow: Double) {
        switch value {
        case ..<3: return (.init(top: 0xF3E7D6, bottom: 0xECDCC6, darkText: true), .init(top: 0x3B4A6B, bottom: 0x34425F, darkText: false), 0)
        case 4: return (.init(top: 0xEFDBBE, bottom: 0xE7CDA9, darkText: true), .init(top: 0x46557D, bottom: 0x3D4B6F, darkText: false), 0)
        case 8: return (.init(top: 0xF3B47D, bottom: 0xEBA066, darkText: false), .init(top: 0x5B5BD6, bottom: 0x4F4FC4, darkText: false), 0)
        case 16: return (.init(top: 0xEF955A, bottom: 0xE68044, darkText: false), .init(top: 0x6D5BEA, bottom: 0x5E4BD8, darkText: false), 0)
        case 32: return (.init(top: 0xE9734B, bottom: 0xDE5F39, darkText: false), .init(top: 0x8B5CF6, bottom: 0x7746E8, darkText: false), 0.1)
        case 64: return (.init(top: 0xD9553B, bottom: 0xC8452F, darkText: false), .init(top: 0xA855F7, bottom: 0x9333EA, darkText: false), 0.15)
        case 128: return (.init(top: 0xE6B84A, bottom: 0xD9A535, darkText: false), .init(top: 0xC026D3, bottom: 0xA21CAF, darkText: false), 0.25)
        case 256: return (.init(top: 0xD8963B, bottom: 0xCA8429, darkText: false), .init(top: 0xDB2777, bottom: 0xBE185D, darkText: false), 0.3)
        case 512: return (.init(top: 0xBA6A2E, bottom: 0xA65B25, darkText: false), .init(top: 0xF43F5E, bottom: 0xE11D48, darkText: false), 0.35)
        case 1024: return (.init(top: 0xA04C72, bottom: 0x8C3F62, darkText: false), .init(top: 0xF97316, bottom: 0xEA580C, darkText: false), 0.45)
        case 2048: return (.init(top: 0x6E51A3, bottom: 0x5C428E, darkText: false), .init(top: 0xFBBF24, bottom: 0xF59E0B, darkText: true), 0.6)
        default: return (.init(top: 0x33505F, bottom: 0x263E4B, darkText: false), .init(top: 0xFDE68A, bottom: 0xF59E0B, darkText: true), 0.7)
        }
    }

    public static func forValue(_ value: Int) -> TileStyle {
        let e = entries(value)
        return TileStyle(
            top: .adaptive(light: e.warm.top, dark: e.dark.top),
            bottom: .adaptive(light: e.warm.bottom, dark: e.dark.bottom),
            foreground: .adaptive(
                light: e.warm.darkText ? 0x5A4A3C : 0xFFFBF5,
                dark: e.dark.darkText ? 0x1F1300 : 0xF9FAFB
            ),
            glow: e.glow
        )
    }

    private init(top: Color, bottom: Color, foreground: Color, glow: Double) {
        self.top = top
        self.bottom = bottom
        self.foreground = foreground
        self.glow = glow
    }
}
