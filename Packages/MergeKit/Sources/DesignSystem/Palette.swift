import SwiftUI
#if canImport(UIKit)
import UIKit
private typealias PlatformColor = UIColor
#elseif canImport(AppKit)
import AppKit
private typealias PlatformColor = NSColor
#endif

#if canImport(UIKit) || canImport(AppKit)
private extension PlatformColor {
    convenience init(hex: UInt32, alpha: Double) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: CGFloat(alpha)
        )
    }
}
#endif

/// MERGE 2048 renk belirteçleri (mimari dokümanı, bölüm 4).
///
/// Her renk iki değer taşır: **Sıcak** (açık görünüm, varsayılan) ve **Koyu**.
/// Hangisinin kullanılacağını sistemin renk şeması belirler; uygulama bunu tema
/// ayarına göre `preferredColorScheme` ile seçer. Ekranlar yalnızca bu adları kullanır.
public enum MergeColor {
    /// Ana arka plan: krem #FAF4EA · koyu #111827
    public static let background = Color.adaptive(light: 0xFAF4EA, dark: 0x111827)
    /// Kartlar: kum #F1E6D6 · #1F2937
    public static let surface = Color.adaptive(light: 0xF1E6D6, dark: 0x1F2937)
    /// Oyun tahtası: kil #DCCBB4 · #273449
    public static let board = Color.adaptive(light: 0xDCCBB4, dark: 0x273449)
    /// Boş hücre
    public static let emptyCell = Color.adaptive(light: 0xE9DCCA, dark: 0x324260)
    /// Ana vurgu: kiremit #D9653B · mor #8B5CF6
    public static let accent = Color.adaptive(light: 0xD9653B, dark: 0x8B5CF6)
    /// İkincil vurgu: hardal #C98A12 · amber #F59E0B
    public static let accentSecondary = Color.adaptive(light: 0xC98A12, dark: 0xF59E0B)
    /// Ana metin: espresso #3A2E25 · #F9FAFB
    public static let textPrimary = Color.adaptive(light: 0x3A2E25, dark: 0xF9FAFB)
    /// İkincil metin
    public static let textSecondary = Color.adaptive(light: 0x8C7B6B, dark: 0x9CA3AF)
    /// İnce çizgiler ve kart kenarları
    public static let hairline = Color.adaptive(light: 0x3A2E25, dark: 0xFFFFFF, lightOpacity: 0.08, darkOpacity: 0.06)
    /// Tahta ve kart gölgesi
    public static let shadow = Color.adaptive(light: 0x7A5A3A, dark: 0x000000, lightOpacity: 0.18, darkOpacity: 0.35)
    /// Vurgu rengi üzerindeki yazı (düğmeler)
    public static let onAccent = Color(hex: 0xFFFFFF)
}

public extension Color {
    /// Açık ve koyu görünümde farklı değer alan renk.
    static func adaptive(light: UInt32, dark: UInt32, lightOpacity: Double = 1, darkOpacity: Double = 1) -> Color {
        #if canImport(UIKit)
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(hex: dark, alpha: darkOpacity)
                : UIColor(hex: light, alpha: lightOpacity)
        })
        #elseif canImport(AppKit)
        return Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(hex: dark, alpha: darkOpacity)
                : NSColor(hex: light, alpha: lightOpacity)
        })
        #else
        return Color(hex: dark, opacity: darkOpacity)
        #endif
    }

    /// `0xRRGGBB` biçiminde renk.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Zemin stili: standart koyu lacivert veya OLED ekranlar için saf siyah.
public enum BackgroundStyle: Sendable {
    case standard
    case midnight
}

private struct BackgroundStyleKey: EnvironmentKey {
    static let defaultValue = BackgroundStyle.standard
}

public extension EnvironmentValues {
    var mergeBackgroundStyle: BackgroundStyle {
        get { self[BackgroundStyleKey.self] }
        set { self[BackgroundStyleKey.self] = newValue }
    }
}

/// Uygulama genelindeki arka plan: hafif radyal gradient.
public struct MergeBackground: View {
    @Environment(\.mergeBackgroundStyle) private var style

    public init() {}

    public var body: some View {
        ZStack {
            style == .midnight ? Color.black : MergeColor.background
            RadialGradient(
                colors: [MergeColor.accent.opacity(style == .midnight ? 0.12 : 0.14), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}
