import SwiftUI

/// Skor ve Best kartı.
public struct ScoreCard: View {
    let title: LocalizedStringKey
    let value: Int
    let highlighted: Bool

    public init(_ title: LocalizedStringKey, value: Int, highlighted: Bool = false) {
        self.title = title
        self.value = value
        self.highlighted = highlighted
    }

    public var body: some View {
        VStack(spacing: 2) {
            Text(title)
                .font(MergeFont.caption)
                .textCase(.uppercase)
                .foregroundStyle(MergeColor.textSecondary)
            Text(value, format: .number)
                .font(MergeFont.scoreValue)
                .foregroundStyle(highlighted ? MergeColor.accentSecondary : MergeColor.textPrimary)
                .contentTransition(.numericText(value: Double(value)))
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, Spacing.s)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .strokeBorder(highlighted ? MergeColor.accentSecondary.opacity(0.5) : MergeColor.hairline)
        )
        .animation(.snappy(duration: 0.25), value: value)
        .accessibilityElement(children: .combine)
    }
}

/// Basıldığında hafifçe küçülen buton stili.
public struct PressableButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}

/// Yuvarlak ikon butonu (Undo, Restart, Pause, Menü). En az 44 pt dokunma alanı.
public struct IconButton: View {
    let systemImage: String
    let label: LocalizedStringKey
    let isEnabled: Bool
    let action: () -> Void

    public init(_ label: LocalizedStringKey, systemImage: String, isEnabled: Bool = true, action: @escaping () -> Void) {
        self.label = label
        self.systemImage = systemImage
        self.isEnabled = isEnabled
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isEnabled ? MergeColor.textPrimary : MergeColor.textSecondary.opacity(0.5))
                .frame(width: 48, height: 48)
                .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: Radius.button, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                        .strokeBorder(MergeColor.hairline)
                )
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!isEnabled)
        .accessibilityLabel(Text(label))
    }
}

/// Ana eylem butonu (Yeni oyun, Devam et).
public struct PrimaryButton: View {
    let title: LocalizedStringKey
    let systemImage: String?
    let style: Style
    let action: () -> Void

    public enum Style: Sendable { case filled, secondary }

    public init(_ title: LocalizedStringKey, systemImage: String? = nil, style: Style = .filled, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.style = style
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if let systemImage {
                    Image(systemName: systemImage)
                }
                Text(title)
            }
            .font(MergeFont.headline)
            .foregroundStyle(style == .filled ? MergeColor.onAccent : MergeColor.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background {
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .fill(style == .filled
                          ? AnyShapeStyle(LinearGradient(colors: [MergeColor.accent, Color.adaptive(light: 0xC4532D, dark: 0x6D3FE0)], startPoint: .top, endPoint: .bottom))
                          : AnyShapeStyle(MergeColor.surface))
            }
            .overlay(
                RoundedRectangle(cornerRadius: Radius.button, style: .continuous)
                    .strokeBorder(style == .filled ? Color.white.opacity(0.15) : MergeColor.hairline)
            )
            .shadow(color: style == .filled ? MergeColor.accent.opacity(0.35) : .clear, radius: 12, y: 6)
        }
        .buttonStyle(PressableButtonStyle())
    }
}

/// Ortalanmış modal kart (Duraklat, Kazandın, Oyun bitti).
public struct ModalCard<Content: View>: View {
    let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        VStack(spacing: Spacing.m) {
            content
        }
        .padding(Spacing.l)
        .frame(maxWidth: 360)
        .background(MergeColor.surface, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08))
        )
        .shadow(color: MergeColor.shadow, radius: 30, y: 12)
        .padding(Spacing.l)
    }
}

public extension View {
    /// Sekme ekranlarındaki gezinme çubuğu: koyu zemin üzerinde saydam, büyük başlık.
    func mergeNavigationChrome() -> some View {
        #if os(iOS)
        self
            .toolbarBackground(.hidden, for: .navigationBar)
        #else
        self
        #endif
    }
}
