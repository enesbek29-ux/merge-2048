import Foundation

#if canImport(AVFoundation)
import AVFoundation
#endif

/// Kısa oyun seslerini kod içinde sentezler ve çalar (ses dosyası yok, telif yok).
///
/// Sesler ilk kullanımda bir kez üretilip bellekte tutulur. Birleşme sesi değer
/// büyüdükçe tizleşir; böylece büyük birleşmeler kulağa da "büyük" gelir.
@MainActor
final class SoundEngine {
    enum Sound: Hashable {
        case move
        case merge(level: Int)
        case win
        case gameOver
    }

    #if canImport(AVFoundation)
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var nextPlayer = 0
    private var buffers: [Sound: AVAudioPCMBuffer] = [:]
    private let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)
    private var isReady = false
    private var failed = false
    #endif

    func play(_ sound: Sound) {
        #if canImport(AVFoundation)
        guard prepare(), let format, let buffer = buffer(for: sound, format: format) else { return }
        // Arama veya başka bir uygulama sesi kesmiş olabilir: motor durduysa yeniden başlat.
        if !engine.isRunning { try? engine.start() }
        guard engine.isRunning else { return }
        let player = players[nextPlayer]
        nextPlayer = (nextPlayer + 1) % players.count
        player.stop()
        player.scheduleBuffer(buffer, at: nil)
        player.play()
        #endif
    }

    #if canImport(AVFoundation)
    private func prepare() -> Bool {
        if isReady { return true }
        if failed { return false }
        guard let format else { failed = true; return false }
        do {
            #if os(iOS)
            try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            #endif
            for _ in 0..<6 {
                let player = AVAudioPlayerNode()
                engine.attach(player)
                engine.connect(player, to: engine.mainMixerNode, format: format)
                players.append(player)
            }
            engine.mainMixerNode.outputVolume = 0.55
            try engine.start()
            isReady = true
        } catch {
            failed = true
        }
        return isReady
    }

    private func buffer(for sound: Sound, format: AVAudioFormat) -> AVAudioPCMBuffer? {
        if let cached = buffers[sound] { return cached }
        let samples = Self.synthesize(sound, sampleRate: format.sampleRate)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        for (index, sample) in samples.enumerated() { channel[index] = sample }
        buffers[sound] = buffer
        return buffer
    }
    #endif

    // MARK: - Sentez

    /// Bir notanın frekansı: A4 = 440 Hz'den yarım ses adımları.
    nonisolated static func frequency(semitonesFromA4 n: Double) -> Double {
        440 * pow(2, n / 12)
    }

    /// Sesin örnekleri (−1…1). Saf fonksiyon: test edilebilir.
    nonisolated static func synthesize(_ sound: Sound, sampleRate: Double) -> [Float] {
        switch sound {
        case .move:
            return tone([(frequency(semitonesFromA4: -5), 0.05)], sampleRate: sampleRate, volume: 0.18, brightness: 0.1)
        case .merge(let level):
            // Pentatonik dizide yükselen notalar: 2 → C5, 4 → D5 …
            let scale: [Double] = [0, 2, 4, 7, 9]
            let step = max(0, level - 1)
            let semitone = 3 + scale[step % scale.count] + 12 * Double(step / scale.count)
            let f = frequency(semitonesFromA4: min(semitone, 30))
            return tone([(f, 0.09), (f * 1.5, 0.07)], sampleRate: sampleRate, volume: 0.32, brightness: 0.35)
        case .win:
            let notes: [Double] = [3, 7, 10, 15]
            return tone(notes.map { (frequency(semitonesFromA4: $0), 0.12) }, sampleRate: sampleRate, volume: 0.35, brightness: 0.4)
        case .gameOver:
            let notes: [Double] = [3, -2, -6]
            return tone(notes.map { (frequency(semitonesFromA4: $0), 0.16) }, sampleRate: sampleRate, volume: 0.3, brightness: 0.15)
        }
    }

    /// Ardışık notalar: sinüs + hafif üst harmonik, yumuşak atak ve sönüm.
    nonisolated private static func tone(_ notes: [(frequency: Double, duration: Double)], sampleRate: Double, volume: Double, brightness: Double) -> [Float] {
        var samples: [Float] = []
        for note in notes {
            let count = Int(note.duration * sampleRate)
            let attack = max(1, Int(0.004 * sampleRate))
            samples.reserveCapacity(samples.count + count)
            for i in 0..<count {
                let t = Double(i) / sampleRate
                let envelope = min(1, Double(i) / Double(attack)) * exp(-t * 28)
                let phase = 2 * Double.pi * note.frequency * t
                let wave = sin(phase) + brightness * sin(2 * phase)
                samples.append(Float(wave / (1 + brightness) * envelope * volume))
            }
        }
        return samples
    }
}
