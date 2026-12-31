import SwiftUI
import AVFoundation

// film mode (F1): a click you can hear on every tick, and a mini trackpad up top showing your finger
@Observable final class Film {
    var on = false { didSet { if on != oldValue { flip() } } }
    @ObservationIgnored private var panel: Panel?
    @ObservationIgnored private let clicks = Clicks()
    @ObservationIgnored private let m: Model

    init(_ m: Model) { self.m = m }

    private func flip() {
        if panel == nil { panel = Panel(PadView(m: m), size: CGSize(width: 260, height: 170), top: true) }
        panel?.present(on)
        if on { clicks.start() }
        Motor.shared.onTick = on ? { [clicks] in clicks.play($0) } : nil
    }
}

struct PadView: View {
    let m: Model
    var body: some View {
        let w = 224.0, h = w * 7680 / 12480, strip = h * Settings.shared.strip, low = Settings.shared.bottom
        let touching = m.touching
        ZStack(alignment: low ? .bottomLeading : .topLeading) {
            Rectangle().fill(.primary.opacity(touching ? 0.16 : 0.08)).frame(height: strip)
            Circle().fill(ink).frame(width: 13, height: 13)
                .position(x: 10 + m.x * (w - 20), y: low ? h - strip / 2 : strip / 2)
                .opacity(touching ? 1 : 0)
        }
        .frame(width: w, height: h, alignment: low ? .bottomLeading : .topLeading)
        .clipShape(.rect(cornerRadius: 16))
        .glassEffect(lens, in: .rect(cornerRadius: 16))
        .animation(.easeOut(duration: 0.15), value: touching)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// tiny made-up clicks, no samples
private final class Clicks {
    private let engine = AVAudioEngine()
    private var players: [AVAudioPlayerNode] = []
    private var next = 0
    private static let fmt = AVAudioFormat(standardFormatWithSampleRate: 44100, channels: 1)!
    private let sounds: [Tick: AVAudioPCMBuffer] = [
        .seam: click(3600, 0.06), .edge: click(3200, 0.10), .lit: click(2700, 0.18), .next: click(3000, 0.24), .notch: click(2300, 0.2), .deep: click(1500, 0.4), .wall: click(900, 0.5),
        .firm: click(1300, 0.42), .off: click(700, 0.5), .on: click(2000, 0.4), .no: click(1000, 0.5), .half: click(2600, 0.25), .ease: click(3000, 0.12),
    ]

    func start() {
        if players.isEmpty {
            for _ in 0..<6 {
                let p = AVAudioPlayerNode()
                engine.attach(p); engine.connect(p, to: engine.mainMixerNode, format: Clicks.fmt); players.append(p)
            }
        }
        guard !engine.isRunning else { return }
        do { try engine.start(); players.forEach { $0.play() } } catch { print("no click sound: \(error)") }
    }

    func play(_ t: Tick) {
        if !engine.isRunning { start() }   // plugging in headphones stops it
        guard engine.isRunning, let b = sounds[t] else { return }
        players[next].scheduleBuffer(b, at: nil, options: .interrupts)
        next = (next + 1) % players.count
    }

    private static func click(_ hz: Double, _ loud: Double) -> AVAudioPCMBuffer {
        let n = 1100, b = AVAudioPCMBuffer(pcmFormat: fmt, frameCapacity: AVAudioFrameCount(n))!
        b.frameLength = b.frameCapacity
        for i in 0..<n {
            let t = Double(i) / 44100
            b.floatChannelData![0][i] = Float(loud * (sin(t * hz * 2 * .pi) + 0.4 * Double.random(in: -1...1)) * exp(-t * 420) * min(1, t / 0.0003))
        }
        return b
    }
}
