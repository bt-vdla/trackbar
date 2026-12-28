import SwiftUI

// plain .primary shapes get washed out on glass. with an opacity on it they don't, even at 1
let ink = Color.primary.opacity(1)
// clear glass so it bends what's behind it, with a light wash so the icons still read over text
let lens = Glass.clear.tint(Color(nsColor: .windowBackgroundColor).opacity(0.3))

// one piece of glass, one color. the only things that move are the highlight, the dot and what you're holding
struct BarView: View {
    let m: Model
    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        ZStack {
            if m.visible {
                glass.transition(calm ? .opacity : .scale(scale: 0.9, anchor: .bottom).combined(with: .opacity).combined(with: .offset(y: 10)))
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .animation(calm ? .easeOut(duration: 0.15) : .spring(duration: 0.34, bounce: 0.24), value: m.visible)
    }

    private var glass: some View {
        ZStack(alignment: .topLeading) {
            Highlight(m: m, calm: calm)
            Controls(m: m, bar: m.bar, zones: m.zones)
            .id(m.bar.id)
            .transition(calm ? .opacity : AnyTransition(.blurReplace))
            FingerDot(m: m)
        }
        .frame(width: AppBar.size.width, height: AppBar.size.height, alignment: .topLeading)
        .animation(.smooth(duration: 0.3), value: m.bar.id)
        .glassEffect(lens, in: .capsule)
    }
}

// keeps its own copy of the bar, since the old one's still fading out after the model's moved on
private struct Controls: View {
    let m: Model
    let bar: AppBar
    let zones: [Hand.Zone]
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(Array(bar.controls.enumerated()), id: \.element.id) { i, c in
                let r = zones[i].range, w = AppBar.size.width
                ControlView(m: m, c: c, held: m.grabbed == i && m.bar.id == bar.id, on: m.hover == i && m.bar.id == bar.id)
                    .frame(width: (r.upperBound - r.lowerBound) * w, height: AppBar.size.height)
                    .offset(x: r.lowerBound * w)
            }
        }
    }
}

// glides to whatever you're on
private struct Highlight: View {
    let m: Model
    let calm: Bool
    var body: some View {
        let i = m.grabbed ?? m.hover
        let r = i.map { m.zones[$0].range } ?? 0.5...0.5
        let w = AppBar.size.width, held = m.grabbed != nil
        Capsule()
            .fill(.primary.opacity(held ? 0.14 : 0.09))
            .frame(width: (r.upperBound - r.lowerBound) * w, height: AppBar.size.height - 2 * AppBar.inset)
            .offset(x: r.lowerBound * w, y: AppBar.inset)
            .opacity(i == nil ? 0 : 1)
            .animation(calm ? nil : .spring(duration: 0.28, bounce: 0.2), value: i)
            .animation(.easeOut(duration: 0.15), value: held)
    }
}

// where your finger is. no animation on purpose, it should feel stuck to you
private struct FingerDot: View {
    let m: Model
    var body: some View {
        let w = AppBar.size.width
        Circle()
            .fill(ink)
            .frame(width: 7, height: 7)
            .position(x: min(max(m.x * w, 26), w - 26), y: AppBar.size.height - 7)
            .opacity(m.touching ? 1 : 0)
            .animation(.easeOut(duration: 0.12), value: m.touching)
    }
}

private struct ControlView: View {
    let m: Model
    let c: Control
    let held: Bool
    let on: Bool     // your finger's here

    private var r: Reading { m.readings[c.id] ?? Reading() }

    var body: some View {
        Group {
            switch c.kind {
            case .button: button
            case .slider: slider
            case .song: song
            case .jog: jog
            case .picker: picker
            }
        }
        .accessibilityElement()
        .accessibilityLabel(c.name)
    }

    private var icon: some View {
        Image(systemName: r.on ? (c.onIcon ?? c.icon) : c.icon)
            .font(.system(size: 18, weight: .medium))
            .contentTransition(.symbolEffect(.replace))
            .animation(.snappy, value: r.on)
            .frame(width: 26)
    }

    private var button: some View {
        icon
            .scaleEffect(on ? 1.22 : 1)   // so you can tell which one you've got
            .animation(.spring(duration: 0.22, bounce: 0.35), value: on)
            .symbolEffect(.bounce.down, options: .speed(1.6), value: m.pulses[c.id] ?? 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var slider: some View {
        HStack(spacing: 8) {
            icon
            Track(value: r.value, held: held)
        }
        .padding(.leading, 12).padding(.trailing, 18)
        .frame(maxHeight: .infinity)
    }

    private var song: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text(r.title).fontWeight(.semibold).lineLimit(1)
                Spacer(minLength: 0)
                if r.seconds > 0 {
                    Text("\(clock(r.value * r.seconds)) / \(clock(r.seconds))").monospacedDigit().foregroundStyle(ink.opacity(0.7)).fixedSize()
                }
            }
            .font(.system(size: 12))
            Track(value: r.value, held: held).frame(height: 10)
        }
        .padding(.horizontal, 18)
        .frame(maxHeight: .infinity)
    }

    private var jog: some View {
        HStack(spacing: 10) {
            icon
            Wheel(m: m, held: held)
        }
        .padding(.leading, 12).padding(.trailing, 18)
        .frame(maxHeight: .infinity)
    }

    private var picker: some View {
        VStack(spacing: 8) {
            Text(r.items.indices.contains(r.index) ? r.items[r.index] : r.title)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .frame(maxWidth: .infinity)
            if !r.items.isEmpty { Pips(count: r.items.count, at: r.index, held: held) }
        }
        .padding(.horizontal, 18)
        .frame(maxHeight: .infinity)
    }

    private func clock(_ s: Double) -> String { String(format: "%d:%02d", Int(s) / 60, Int(s) % 60) }
}

// gets fatter while you hold it
private struct Track: View {
    let value: Double
    let held: Bool
    var body: some View {
        GeometryReader { g in
            let h = held ? 10.0 : 5.0
            ZStack(alignment: .leading) {
                Capsule().fill(.primary.opacity(0.18))
                Rectangle().fill(ink).frame(width: g.size.width * min(max(value, 0), 1))
            }
            .frame(height: h)
            .clipShape(.capsule)
            .frame(maxHeight: .infinity)
        }
        .frame(height: 10)
        .animation(.spring(duration: 0.25, bounce: 0.3), value: held)
        .animation(held ? nil : .smooth(duration: 0.25), value: value)
    }
}

// little ruler that rolls under your finger
private struct Wheel: View {
    let m: Model
    let held: Bool
    var body: some View {
        let off = m.wheel * AppBar.size.width
        Canvas { ctx, s in
            let gap = 9.0, mid = s.width / 2
            var x = off.truncatingRemainder(dividingBy: gap) - gap
            var n = Int((-off / gap).rounded(.towardZero)) - 1
            while x < s.width + gap {
                let near = 1 - min(abs(x - mid) / mid, 1), h = n % 5 == 0 ? 18.0 : 10.0
                ctx.fill(Path(roundedRect: CGRect(x: x - 1, y: (s.height - h) / 2, width: 2, height: h), cornerRadius: 1),
                         with: .color(.primary.opacity(near * (held ? 0.85 : 0.5))))
                x += gap; n += 1
            }
        }
        .frame(height: 20)
    }
}

// one pip per tab, the current one's long. past 15 it only shows the ones around you
private struct Pips: View {
    let count: Int, at: Int
    let held: Bool
    var body: some View {
        let show = min(count, 15), lo = min(max(at - show / 2, 0), count - show)
        HStack(spacing: 4) {
            ForEach(lo..<(lo + show), id: \.self) { i in
                Capsule().fill(ink.opacity(i == at ? 1 : 0.3)).frame(width: i == at ? 18 : 6, height: held ? 7 : 5)
            }
        }
        .frame(height: 7)
        .animation(.spring(duration: 0.22, bounce: 0.25), value: at)
        .animation(.spring(duration: 0.22, bounce: 0.25), value: held)
    }
}
