import AppKit

enum Tick { case edge, notch, firm }

// the trackpad's haptic motor, driven directly so we pick the shape. apple's api only has three fixed taps
final class Motor {
    static let shared = Motor()
    var strength: Float = 0.7
    var onTick: ((Tick) -> Void)?   // film mode clicks along

    private let q = DispatchQueue(label: "ticks", qos: .userInteractive)   // a tick blocks ~3.6 ms
    private var ref: CFTypeRef?
    private var shapes: [Tick: MT.Ref] = [:]
    private var last = 0.0
    private let play = MT.sym("MTActuationActuate", (@convention(c) (MT.Ref, MT.Ref, UInt32, Float, Float) -> Int32).self)

    func open(_ id: UInt64) {
        guard let create = MT.sym("MTActuatorCreateFromDeviceID", (@convention(c) (UInt64) -> Unmanaged<CFTypeRef>?).self),
              let open = MT.sym("MTActuatorOpen", (@convention(c) (CFTypeRef) -> Int32).self),
              let make = MT.sym("MTActuationCreateFromDictionary", (@convention(c) (CFDictionary, Int32) -> MT.Ref?).self),
              let r = create(id)?.takeRetainedValue(), open(r) == 0 else { return }
        ref = r
        // one short bump with no tone on top. that's what makes it a notch and not a buzz
        for (tick, amp, ms) in [(Tick.edge, 0.35, 3.0), (.notch, 0.6, 4.0), (.firm, 1.0, 6.0)] {
            let shape: [String: Any] = ["BaseWaveform": ["Type": "Gaussian", "Amplitude": amp, "DurationMS": ms], "Tones": [Any]()]
            shapes[tick] = make(shape as CFDictionary, 0)
        }
    }

    func tick(_ kind: Tick) {
        let t = now()
        guard kind == .firm || t - last > 0.014 else { return }   // any faster and it turns into a buzz
        last = t
        onTick?(kind)
        guard strength > 0.01 else { return }
        guard let ref, let shape = shapes[kind], let play else {
            NSHapticFeedbackManager.defaultPerformer.perform(kind == .firm ? .levelChange : .alignment, performanceTime: .now)
            return
        }
        let level = strength
        q.async { _ = play(shape, Unmanaged.passUnretained(ref).toOpaque(), 0, level, 0) }
    }
}
