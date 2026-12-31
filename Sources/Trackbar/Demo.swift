import SwiftUI

// Trackbar --demo: a fake finger plays with the real bar for 7 s, then says how smooth it was.
// no haptics, and it doesn't change your volume or anything
final class Demo: NSObject {
    private let m = Model()
    private var t0 = 0.0, last = 0.0, gaps: [Double] = [], state = 0
    private var link: CADisplayLink?

    static let volume = 0.82   // about where its key is

    static func run() -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let d = Demo()
        Motor.shared.strength = 0
        d.m.pose(.everywhere, ["Brightness": Reading(value: 0.8), "Volume": Reading(value: 0.4)], x: 0, hover: nil, grabbed: nil)
        let p = Panel(BarView(m: d.m).padding(.bottom, 16), size: BarView.window)
        d.m.onShow = { p.present($0) }
        d.link = NSScreen.main?.displayLink(target: d, selector: #selector(step))
        d.link?.add(to: .main, forMode: .common)
        app.run()
        exit(0)
    }

    @objc private func step(_ l: CADisplayLink) {
        let t = now()
        if t0 == 0 { t0 = t; last = t }
        if t - t0 > 0.3 { gaps.append(t - last) }
        last = t
        let s = t - t0
        // --demo hammer: switch apps as fast as we can with a finger down. it used to crash
        if CommandLine.arguments.contains("hammer") {
            if state == 0 { state = 1; m.handle(.down(0.5), t) }
            m.use(AppBar.all.randomElement()!)
            m.handle(.move(.random(in: 0...1)), t)
            if Int.random(in: 0..<40) == 0 { m.handle(.up, t); m.handle(.down(.random(in: 0...1)), t) }
            if Int.random(in: 0..<90) == 0 { m.letGo(); state = 0 }
            if s > 15 { print("survived \(gaps.count) switches"); exit(0) }
            return
        }
        func ease(_ a: Double, _ b: Double, _ from: Double, _ to: Double) -> Double {
            let k = min(max((s - from) / (to - from), 0), 1)
            return a + (b - a) * k * k * (3 - 2 * k)
        }
        switch s {
        case ..<0.4: break
        case ..<2.0:   // sweep across, then back to volume
            if state == 0 { state = 1; m.handle(.down(0.1), t) }
            m.handle(.move(s < 1.2 ? ease(0.1, 0.97, 0.55, 1.2) : ease(0.97, Demo.volume, 1.2, 1.7)), t)
        case ..<3.4: m.handle(.move(Demo.volume + 0.08 * sin((s - 2) * 5)), t)
        case ..<3.6: if state == 1 { state = 2; m.handle(.up, t) }
        case ..<3.8:
            if state == 2 {
                state = 3
                m.use(.spotify)
                m.readings["Song"] = Shot.song(0.2)
                m.handle(.down(0.36), t)
            }
        case ..<5.6: m.handle(.move(ease(0.36, 0.55, 3.8, 5.4)), t)
        case ..<5.8: if state == 3 { state = 4; m.handle(.up, t) }
        case ..<7: break
        default:
            let want = l.duration, sorted = gaps.sorted(), late = gaps.filter { $0 > want * 1.5 }.count
            var u = rusage()
            getrusage(RUSAGE_SELF, &u)
            let cpu = Double(u.ru_utime.tv_sec + u.ru_stime.tv_sec) + Double(u.ru_utime.tv_usec + u.ru_stime.tv_usec) / 1e6
            print(String(format: "%.0f fps, %d of %d frames late, worst %.1f ms, %.0f%% of one core", Double(gaps.count) / gaps.reduce(0, +), late, gaps.count, sorted.last! * 1000, cpu / s * 100))
            exit(0)
        }
    }
}
