import DesignSystem
import Progression
import SwiftUI

extension View {
    /// Yeni açılan başarımı ekranın üstünde kısa süre gösterir.
    func achievementBanner(_ center: AchievementCenter) -> some View {
        modifier(AchievementBannerModifier(center: center))
    }
}

private struct AchievementBannerModifier: ViewModifier {
    let center: AchievementCenter
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            if let id = center.banner {
                BannerView(id: id)
                    .id(id)
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
                    // Bildirim oyunun üst çubuğunun üstünde durur; dokunuşları engellememeli
                    // (ör. Menü ve Duraklat düğmeleri). Kısa süre sonra kendiliğinden kapanır.
                    .allowsHitTesting(false)
                    .task(id: id) {
                        try? await Task.sleep(for: .seconds(2.6))
                        guard !Task.isCancelled else { return }
                        dismiss()
                    }
                    .padding(.top, Spacing.xs)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: center.banner)
    }

    private func dismiss() {
        withAnimation { center.dismissBanner() }
    }
}

private struct BannerView: View {
    let id: AchievementID

    var body: some View {
        HStack(spacing: Spacing.s) {
            Image(systemName: id.symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color(hex: 0x1F1300))
                .frame(width: 38, height: 38)
                .background(
                    LinearGradient(colors: [Color(hex: 0xFBBF24), MergeColor.accentSecondary], startPoint: .topLeading, endPoint: .bottomTrailing),
                    in: Circle()
                )
            VStack(alignment: .leading, spacing: 1) {
                Text("Achievement Unlocked")
                    .font(MergeFont.caption)
                    .foregroundStyle(MergeColor.accentSecondary)
                Text(LocalizedStringKey(id.title))
                    .font(MergeFont.headline)
                    .foregroundStyle(MergeColor.textPrimary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.m)
        .padding(.vertical, Spacing.s)
        .frame(maxWidth: 420)
        .background(.ultraThinMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(MergeColor.accentSecondary.opacity(0.4)))
        .shadow(color: .black.opacity(0.4), radius: 16, y: 6)
        .padding(.horizontal, Spacing.m)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
    }
}
