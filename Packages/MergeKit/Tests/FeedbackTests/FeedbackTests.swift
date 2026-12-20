@testable import Feedback
import MergeCore
import Testing

@Suite("Ses ve titreşim seçimi")
@MainActor
struct FeedbackCueTests {
    @Test("Kazanma ve kaybetme her şeyin önüne geçer")
    func priorities() {
        let win = FeedbackCenter.cue(for: [.merged(value: 2048, count: 2), .won])
        #expect(win?.sound == .win)
        #expect(win?.haptic == .success)
        #expect(win?.priority == 2)
        let over = FeedbackCenter.cue(for: [.moved, .gameOver])
        #expect(over?.sound == .gameOver)
        #expect(over?.haptic == .failure)
    }

    @Test("Birleşme sesi en büyük değere göre; zincir güçlü titreşim verir")
    func merges() {
        let small = FeedbackCenter.cue(for: [.moved, .merged(value: 4, count: 2), .merged(value: 16, count: 2)])
        #expect(small?.sound == .merge(level: 4))
        #expect(small?.haptic == .light)
        let big = FeedbackCenter.cue(for: [.merged(value: 256, count: 2)])
        #expect(big?.haptic == .medium)
        let chain = FeedbackCenter.cue(for: [.merged(value: 8, count: 4), .chain(length: 4)])
        #expect(chain?.haptic == .strong)
        #expect(chain?.priority == 1)
    }

    @Test("Yalnızca hareket hafif bir ses; ilgisiz olaylar sessiz")
    func quiet() {
        #expect(FeedbackCenter.cue(for: [.moved, .spawned(value: 2)])?.sound == .move)
        #expect(FeedbackCenter.cue(for: [.spawned(value: 2)]) == nil)
        #expect(FeedbackCenter.cue(for: [.scoreChanged(total: 4, delta: 4)]) == nil)
    }

    @Test("Sentezlenen sesler kısa, sınırlı ve tizleşen")
    func synthesis() {
        for sound in [SoundEngine.Sound.move, .merge(level: 1), .merge(level: 11), .win, .gameOver] {
            let samples = SoundEngine.synthesize(sound, sampleRate: 44_100)
            #expect(!samples.isEmpty)
            #expect(samples.count < 44_100)   // 1 saniyeden kısa
            #expect(samples.allSatisfy { abs($0) <= 1 })
        }
        #expect(SoundEngine.frequency(semitonesFromA4: 12) == 880)
    }
}
