import Foundation

#if canImport(UIKit)
import QuartzCore
import UIKit
#endif

/// Ekran yenilemesiyle eş zamanlı kare saati.
///
/// iOS'ta `CADisplayLink` kullanır (ProMotion ekranlarda 120 Hz'e kadar). Diğer
/// platformlarda (macOS testleri) basit bir zamanlayıcı görevine düşer. Fizik motoru
/// sabit adımla çalıştığı için kare hızı oyunun davranışını değiştirmez, yalnızca akıcılığını.
@MainActor
final class FrameDriver {
    typealias Handler = @MainActor (_ deltaTime: Double) -> Void

    private(set) var isRunning = false

    #if canImport(UIKit)
    private var link: CADisplayLink?
    private var proxy: DisplayLinkProxy?
    #else
    private var task: Task<Void, Never>?
    #endif

    func start(_ handler: @escaping Handler) {
        stop()
        isRunning = true
        #if canImport(UIKit)
        let proxy = DisplayLinkProxy(handler: handler)
        let link = CADisplayLink(target: proxy, selector: #selector(DisplayLinkProxy.tick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.proxy = proxy
        self.link = link
        #else
        task = Task { @MainActor in
            var last = Date()
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                let now = Date()
                handler(now.timeIntervalSince(last))
                last = now
            }
        }
        #endif
    }

    func stop() {
        isRunning = false
        #if canImport(UIKit)
        link?.invalidate()
        link = nil
        proxy = nil
        #else
        task?.cancel()
        task = nil
        #endif
    }
}

#if canImport(UIKit)
/// `CADisplayLink` hedefini güçlü tutar; sürücünün kendisi döngüye girmez.
@MainActor
private final class DisplayLinkProxy: NSObject {
    private let handler: FrameDriver.Handler
    private var lastTimestamp: CFTimeInterval?

    init(handler: @escaping FrameDriver.Handler) {
        self.handler = handler
    }

    @objc func tick(_ link: CADisplayLink) {
        defer { lastTimestamp = link.timestamp }
        guard let last = lastTimestamp else { return }
        handler(link.timestamp - last)
    }
}
#endif
