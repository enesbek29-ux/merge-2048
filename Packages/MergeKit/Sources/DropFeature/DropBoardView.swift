import DesignSystem
import DropEngine
import SwiftUI

/// Drop Mode oyun alanı: bloklar, nişan çizgisi, tehlike çizgisi, birleşme halkaları.
///
/// Her karede değişen fizik durumu tek bir `Canvas` içinde çizilir; onlarca blok için
/// ayrı SwiftUI görünümü oluşturmaktan çok daha hafiftir.
struct DropBoardView: View {
    let model: DropViewModel
    let geometry: DropGeometry

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let danger = Color(hex: 0xF43F5E)
    /// Bloklar köşelere kadar yuvarlanabildiği için köşe yarıçapı küçük tutulur;
    /// büyük yarıçap köşedeki blokları keserdi.
    private static let cornerRadius: CGFloat = 10

    /// Bir karede çizilecek her şey. Değerler `body` içinde okunur ki SwiftUI'nin
    /// gözlem takibi her fizik karesinde tuvali yeniden çizdirsin.
    private struct Frame {
        var bodies: [DropBody]
        var pulses: [DropPulse]
        var time: Double
        var dangerLevel: Double
        var dangerY: Double
        var dropY: Double
        var showAim: Bool
        var isAiming: Bool
        var canDrop: Bool
        var aimX: Double
        var currentValue: Int
        var currentRadius: Double
    }

    var body: some View {
        let frame = Frame(
            bodies: model.bodies,
            pulses: model.pulses,
            time: model.time,
            dangerLevel: model.dangerLevel,
            dangerY: model.config.dangerY,
            dropY: model.config.dropY,
            showAim: model.isSimulating,
            isAiming: model.isAiming,
            canDrop: model.canDrop,
            aimX: model.aimX,
            currentValue: model.currentValue,
            currentRadius: model.currentRadius
        )
        ZStack {
            RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                .fill(MergeColor.board)
                .overlay(
                    RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous)
                        .strokeBorder(MergeColor.hairline)
                )
                .shadow(color: .black.opacity(0.35), radius: 24, y: 10)

            Canvas(rendersAsynchronously: false) { context, _ in
                drawDangerLine(frame, in: &context)
                drawAim(frame, in: &context)
                for body in frame.bodies {
                    drawBody(value: body.value, x: body.x, y: body.y, radius: body.radius, in: &context)
                }
                if !reduceMotion {
                    drawPulses(frame, in: &context)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))
        }
        .frame(width: geometry.size.width, height: geometry.size.height)
        .contentShape(Rectangle())
        .gesture(dragGesture)
    }

    // MARK: - Çizim

    private func drawDangerLine(_ frame: Frame, in context: inout GraphicsContext) {
        let y = geometry.length(frame.dangerY)
        var path = Path()
        path.move(to: CGPoint(x: geometry.length(0.25), y: y))
        path.addLine(to: CGPoint(x: geometry.size.width - geometry.length(0.25), y: y))

        let level = frame.dangerLevel
        let color: Color
        if level > 0 {
            // Süre doldukça daha hızlı ve daha parlak yanıp söner.
            let blink = reduceMotion ? 1 : 0.55 + 0.45 * sin(frame.time * (8 + 10 * level))
            color = Self.danger.opacity(0.45 + 0.55 * level * blink)
        } else {
            color = MergeColor.textSecondary.opacity(0.28)
        }
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: max(1.5, geometry.length(0.05)), lineCap: .round, dash: [geometry.length(0.22), geometry.length(0.16)]))

        if level > 0 {
            let band = CGRect(x: 0, y: 0, width: geometry.size.width, height: y)
            context.fill(Path(band), with: .linearGradient(
                Gradient(colors: [Self.danger.opacity(0.18 * level), .clear]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: y)
            ))
        }
    }

    private func drawAim(_ frame: Frame, in context: inout GraphicsContext) {
        guard frame.showAim else { return }
        let radius = frame.currentRadius
        let x = frame.aimX
        let center = geometry.point(x: x, y: frame.dropY)

        // Bırakma yönünü gösteren ince kesik çizgi.
        var guide = Path()
        guide.move(to: CGPoint(x: center.x, y: center.y + geometry.length(radius)))
        guide.addLine(to: CGPoint(x: center.x, y: geometry.size.height))
        context.stroke(
            guide,
            with: .color(MergeColor.textPrimary.opacity(frame.isAiming ? 0.22 : 0.1)),
            style: StrokeStyle(lineWidth: 1.5, dash: [4, 6])
        )

        var preview = context
        preview.opacity = frame.canDrop ? 1 : 0.35
        drawBody(value: frame.currentValue, x: x, y: frame.dropY, radius: radius, in: &preview)
    }

    private func drawBody(value: Int, x: Double, y: Double, radius: Double, in context: inout GraphicsContext) {
        let style = TileStyle.forValue(value)
        let center = geometry.point(x: x, y: y)
        let r = geometry.length(radius)
        let rect = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
        let circle = Path(ellipseIn: rect)

        if style.glow > 0 {
            var glow = context
            glow.addFilter(.shadow(color: style.top.opacity(style.glow), radius: r * 0.45))
            glow.fill(circle, with: .color(style.bottom))
        }
        context.fill(circle, with: .linearGradient(
            Gradient(colors: [style.top, style.bottom]),
            startPoint: CGPoint(x: rect.minX, y: rect.minY),
            endPoint: CGPoint(x: rect.maxX, y: rect.maxY)
        ))
        // Üstte hafif parlaklık: blok "cam bilye" gibi dursun.
        let shine = CGRect(x: rect.minX + r * 0.35, y: rect.minY + r * 0.18, width: r * 0.9, height: r * 0.5)
        context.fill(Path(ellipseIn: shine), with: .color(.white.opacity(0.10)))
        context.stroke(circle, with: .color(.white.opacity(0.08)), lineWidth: 1)

        let text = Text(verbatim: "\(value)")
            .font(MergeFont.tile(value: value, side: r * 1.7))
            .foregroundColor(style.foreground)
        context.draw(text, at: center, anchor: .center)
    }

    private func drawPulses(_ frame: Frame, in context: inout GraphicsContext) {
        for pulse in frame.pulses {
            let progress = min(1, max(0, (frame.time - pulse.born) / DropViewModel.pulseLifetime))
            let style = TileStyle.forValue(pulse.value)
            let r = geometry.length(pulse.radius * (1 + 0.6 * progress))
            let center = geometry.point(x: pulse.x, y: pulse.y)
            let ring = Path(ellipseIn: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
            let width = geometry.length(0.12 + 0.04 * Double(min(pulse.chainIndex, 4))) * (1 - progress)
            context.stroke(ring, with: .color(style.top.opacity(0.9 * (1 - progress))), lineWidth: max(0.5, width))
        }
    }

    // MARK: - Hareket

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                model.aim(at: geometry.worldX(fromScreen: value.location.x))
            }
            .onEnded { value in
                model.release(at: geometry.worldX(fromScreen: value.location.x))
            }
    }
}
