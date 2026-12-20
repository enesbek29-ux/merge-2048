import SwiftUI

/// MERGE 2048 renk belirteçleri (mimari dokümanı, bölüm 4).
///
/// İlk sürüm koyu temadır. Açık tema eklendiğinde yalnızca bu dosyadaki
/// değerler ortama göre seçilir; ekranlar `MergeColor` adlarını kullanmaya devam eder.
public enum MergeColor {
    /// Ana arka plan #111827
    public static let background = Color(hex: 0x111827)
    /// İkincil arka plan (kartlar) #1F2937
    public static let surface = Color(hex: 0x1F2937)
    /// Oyun tahtası #273449
    public static let board = Color(hex: 0x273449)
    /// Boş hücre
    public static let emptyCell = Color(hex: 0x324260)
    /// Ana vurgu #8B5CF6
    public static let accent = Color(hex: 0x8B5CF6)
    /// İkincil vurgu #F59E0B
    public static let accentSecondary = Color(hex: 0xF59E0B)
    /// Ana metin #F9FAFB
    public static let textPrimary = Color(hex: 0xF9FAFB)
    /// İkincil metin #9CA3AF
    public static let textSecondary = Color(hex: 0x9CA3AF)
    /// İnce çizgiler ve kart kenarları
    public static let hairline = Color.white.opacity(0.06)
}

public extension Color {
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
                colors: [MergeColor.accent.opacity(style == .midnight ? 0.12 : 0.18), .clear],
                center: .top,
                startRadius: 0,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}
