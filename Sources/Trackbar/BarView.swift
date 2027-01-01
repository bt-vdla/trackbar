import SwiftUI

// plain .primary shapes get washed out on glass. with an opacity on it they don't, even at 1
let ink = Color.primary.opacity(1)
// clear glass so it bends what's behind it, with a light wash so the icons still read over text
let lens = Glass.clear.tint(Color(nsColor: .windowBackgroundColor).opacity(0.3))

// apple's touch bar, down to the greys. all of it's measured off the real one
extension Color {
    init(_ hex: UInt32) { self.init(red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255) }
    static let keycap = Color(0x444444), seam = Color(0x373737), lit = Color(0x9E9E9E)
    static let held = Color(0x565656)   // the wide ones. lit would swallow the white line on them
}

// --shot flat only. glass can't draw off screen
var flat = false

extension EnvironmentValues { @Entry var glass = false }

struct BarView: View {
    let m: Model
    var look: Bool?   // nil = whatever you picked
    @Environment(\.accessibilityReduceMotion) private var calm
    static let edge = 6.0   // black around the keys
    static let window = CGSize(width: AppBar.short + AppBar.nextWidth + AppBar.stripGap + 80, height: 110)   // room for the shadow, and the smart key even if it's off
    // a small screen, or big text
    static var fits: Double { min(1, ((NSScreen.main?.frame.width ?? 9999) - 16) / (AppBar.size.width + 2 * edge)) }
    static func tall(_ glass: Bool) -> Double { glass ? 38 : AppBar.size.height }   // no black around it, so the keys take the room

    var body: some View {
        let glass = look ?? Settings.shared.glass
        Group { if glass { clear } else { black } }
            .overlay(alignment: .topLeading) { tip(glass) }
            .scaleEffect(BarView.fits, anchor: .bottom)
            .environment(\.glass, glass)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .animation(calm ? .easeOut(duration: 0.15) : .spring(duration: 0.38, bounce: m.visible ? 0.16 : 0), value: m.visible)
    }

    // what the one you're on is called. for tabs it's the whole title
    private func tip(_ glass: Bool) -> some View {
        ZStack {
            if m.visible, let i = m.hover, let t = AppBar.tip(i, m.bar, frames: m.bar.frames(open: m.opened), m.readings, first: m.firstTab, inset: AppBar.inset(glass)) {
                Text(t.name).font(.system(size: 13, weight: .medium)).lineLimit(1).foregroundStyle(glass ? ink : .white)
                    .padding(.horizontal, 11).frame(width: t.width, height: 26)
                    .modifier(Tip(glass: glass))
                    .position(x: t.x + (glass ? 0 : BarView.edge), y: -21)
                    .animation(calm ? nil : .spring(duration: 0.2, bounce: 0.1), value: t.x)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: m.hover == nil)
        .accessibilityHidden(true)   // the key says it already
    }

    private func keys(_ h: Double) -> some View {
        ZStack(alignment: .topLeading) {
            Keys(m: m, bar: m.bar, frames: m.bar.frames(open: m.opened), from: 0, to: m.bar.mine).id(m.bar.id)
                .transition(m.from.map { calm ? .opacity : .opacity.combined(with: .scale(scale: 0.12, anchor: UnitPoint(x: $0, y: 0.5))) } ?? .opacity)   // out of the key you pressed
            // stays put while the app side changes
            if m.bar.mine < m.bar.controls.count {
                Keys(m: m, bar: m.bar, frames: m.bar.frames(open: m.opened), from: m.bar.mine, to: m.bar.controls.count)
                    .transition(calm ? .opacity : .opacity.combined(with: .offset(x: -60)))
            }
        }
        .frame(width: AppBar.size.width, height: h, alignment: .topLeading)
        .animation(m.from != nil && !calm ? .spring(duration: 0.34, bounce: 0.18) : .easeOut(duration: 0.18), value: m.bar.id)
        .animation(calm ? nil : .spring(duration: 0.26, bounce: 0.12), value: m.opened)
        .animation(calm ? nil : .spring(duration: 0.26, bounce: 0.12), value: m.bar.controls.contains { $0.id == AppBar.mic.id })   // someone's calling
    }

    // opens out of a little pill and folds back into one
    private var black: some View {
        let full = m.visible || calm, w = AppBar.size.width, h = BarView.tall(false), e = BarView.edge
        return keys(h)
            .opacity(m.visible ? 1 : 0)
            .frame(width: full ? w + 2 * e : 130, height: full ? h + 2 * e : 34)
            .background(.black)
            .clipShape(.rect(cornerRadius: full ? 11 : 17, style: .continuous))
            .compositingGroup()   // or every key gets its own shadow
            .shadow(color: .black.opacity(0.35), radius: 14, y: 5)
            .opacity(m.visible ? 1 : 0)
            .environment(\.colorScheme, .dark)
    }

    // every key's its own piece of glass, so there's nothing around them to unfold
    private var clear: some View {
        keys(BarView.tall(true))
            .scaleEffect(m.visible || calm ? 1 : 0.9, anchor: .bottom)
            .opacity(m.visible ? 1 : 0)
            .padding(.bottom, 2)
    }
}

// one side of the bar. keeps its own copy, since the old one's still fading out after the model's moved on
struct Keys: View {
    let m: Model
    let bar: AppBar
    let frames: [(x: Double, width: Double)?]
    let from: Int, to: Int
    var hidden: String?   // the one you're dragging around in settings
    @Environment(\.glass) private var glass

    var body: some View {
        let h = BarView.tall(glass)
        ZStack(alignment: .topLeading) {
            if glass {
                GlassEffectContainer(spacing: 0) {
                    ZStack(alignment: .topLeading) {
                        ForEach(panes, id: \.id) { p in
                            Color.clear.frame(width: p.width, height: h).modifier(Pane(fill: p.fill)).offset(x: p.x)
                        }
                    }
                    .frame(width: AppBar.size.width, height: h, alignment: .topLeading)
                }
            }
            // by name, or the strip's keys would swap places whenever the app has a different number of them
            ForEach(Array(zip(from..<to, bar.controls[from..<to])), id: \.1.id) { i, c in
                let here = m.bar.id == bar.id, on = m.hover == i && here
                if let f = frames[i] {
                    KeyView(m: m, c: c, width: f.width, first: !c.joined || m.opened == i, last: i + 1 == to || !bar.controls[i + 1].joined || m.opened == i,
                            open: m.opened == i && here, held: m.grabbed == i && here, on: on)
                        .frame(width: f.width, height: h)
                        .offset(x: f.x)
                        .opacity(c.id == hidden ? 0 : 1)
                        .zIndex(on ? 1 : 0)
                        .transition(.opacity)
                }
            }
        }
        .frame(width: AppBar.size.width, height: h, alignment: .topLeading)
    }

    // joined keys share one
    private var panes: [(id: String, x: Double, width: Double, fill: UInt32?)] {
        var out: [(id: String, x: Double, width: Double, fill: UInt32?)] = []
        for i in from..<to {
            guard let f = frames[i] else { continue }
            let c = bar.controls[i]
            if c.joined, m.opened != i, let l = out.last { out[out.count - 1].width = f.x + f.width - l.x } else { out.append((c.id, f.x, f.width, c.id == AppBar.nextKey ? m.readings[c.id]?.fill : c.fill)) }
        }
        return out
    }
}

private struct Tip: ViewModifier {
    let glass: Bool
    func body(content: Content) -> some View {
        if glass { content.modifier(Pane()) } else { content.background(.black, in: .capsule).shadow(color: .black.opacity(0.3), radius: 6, y: 2) }
    }
}

struct Pane: ViewModifier {
    var fill: UInt32?
    func body(content: Content) -> some View {
        if flat { content.background(fill.map { Color($0) } ?? Color(nsColor: .windowBackgroundColor).opacity(0.6), in: .capsule) }
        else { content.glassEffect(fill.map { .regular.tint(Color($0)) } ?? .regular, in: .capsule) }
    }
}

struct KeyView: View {
    let m: Model
    let c: Control
    let width: Double
    let first: Bool, last: Bool   // which ends of a joined key we are, so only those get round corners
    let open: Bool                // a strip key that's a slider right now
    let held: Bool
    let on: Bool                  // your finger's here
    @Environment(\.accessibilityReduceMotion) private var calm
    @Environment(\.glass) private var glass

    private var r: Reading { c.read == nil ? Reading() : m.readings[c.id] ?? Reading() }   // names repeat between bars
    private var isKey: Bool { !c.drags || (c.opens != nil && !open) }
    private var selected: Bool { (r.on && (c.onIcon == nil || c.lights) || r.lit) && isKey }
    private var bright: Bool { selected && fill == nil }   // a light key with a dark icon, so you can tell with your finger on it too
    private var level: Glyph.Level? { c.level ? m.readings[c.id].map { ($0.value, $0.hushed) } ?? (1, false) : nil }
    private var fill: UInt32? { c.fill(r) }

    var body: some View {
        ZStack {
            if glass { shine } else { back }
            face.foregroundStyle(bright ? (glass ? Color(nsColor: .windowBackgroundColor) : .black) : glass && fill == nil ? ink : .white)
        }
        // you're looking at the screen, not your hand, so the one you've got steps forward
        .scaleEffect(on && isKey && !calm ? 1.14 : 1)
        .animation(.spring(duration: 0.18, bounce: 0.25), value: on)
        .phaseAnimator([1, calm ? 1 : 0.88, 1], trigger: m.pulses[c.id] ?? 0) { v, s in v.scaleEffect(s) } animation: { _ in .spring(duration: 0.13, bounce: 0.3) }
        .accessibilityElement()
        .accessibilityLabel(c.name(r))
    }

    // on glass the key you're on just gets brighter
    private var shine: some View {
        Capsule().fill((fill == nil ? Color.primary : .white).opacity(bright ? 0.85 : on && isKey ? 0.26 : selected ? 0.2 : 0))
            .background { if r.on, let f = c.onFill { Capsule().fill(Color(f)) } }   // it shares its glass with the ones next to it
            .padding(3)
    }

    private var back: some View {
        let l = first || on ? 5.5 : 0, t = last || on ? 5.5 : 0
        let color = bright ? Color(on ? 0xFFFFFF : 0xDEDEDE) : on && isKey || selected ? fill.map { Color($0) } ?? .lit : on || held ? .held : Color(fill ?? 0x444444)
        return UnevenRoundedRectangle(topLeadingRadius: l, bottomLeadingRadius: l, bottomTrailingRadius: t, topTrailingRadius: t, style: .continuous)
            .fill(color)
            .overlay { if on, isKey, !bright, fill != nil || calm { RoundedRectangle(cornerRadius: 5.5, style: .continuous).fill(.white.opacity(c.id == AppBar.nextKey ? 0.1 : 0.25)) } }
            .background(alignment: .leading) { if !first, !on { Rectangle().fill(Color.seam).frame(width: AppBar.seam + 1).offset(x: -AppBar.seam) } }
    }

    @ViewBuilder private var face: some View {
        switch c.kind {
        case .button: button
        case .slider: if isKey { Glyph(name: c.icon, level: level) } else { slider }
        case .song: song
        case .jog: if isKey { Glyph(name: c.icon) } else { jog }
        case .picker: if isKey { app } else { picker }
        }
    }

    @ViewBuilder private var button: some View {
        if c.id == AppBar.nextKey { smart }
        else if let word = c.word(r) { Text(word).font(.system(size: 15)).lineLimit(1).padding(.horizontal, 6) }
        else {
            HStack(spacing: 7) {
                if let k = r.cover { Art(cover: k, size: 20) }
                Glyph(name: r.on ? c.onIcon ?? c.icon : c.icon, level: level)
                if let l = c.label { Text(l).font(.system(size: 15)).lineLimit(1).minimumScaleFactor(0.8) }
            }
            .padding(.horizontal, c.label == nil ? 0 : 8)
            // there's more under this one
            .overlay(alignment: .bottomTrailing) { if c.deep != nil { Circle().frame(width: 3.5, height: 3.5).opacity(0.7).offset(x: 7, y: 1) } }
        }
    }

    // the app's own icon if it takes you there. if not, what it does
    private var smart: some View {
        HStack(spacing: 6) {
            if !r.home.isEmpty, let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: r.home) { Image(nsImage: NSWorkspace.shared.icon(forFile: u.path)).resizable().frame(width: 20, height: 20) }
            else if !r.icon.isEmpty { Glyph(name: r.icon).fixedSize().scaleEffect(0.9) }
            if r.title.isEmpty { Glyph(name: c.icon).opacity(0.35) }   // still thinking
            Text(r.title).font(.system(size: 15, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7)
        }
        .padding(.horizontal, 8)
        .id(r.ids)
        .transition(.opacity)
        .animation(.easeOut(duration: 0.2), value: r.ids)
    }

    private var slider: some View {
        ZStack {
            HStack {
                Glyph(name: c.icon, level: level).frame(width: 26)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 7)
            line
        }
    }

    private var line: some View {
        Line(value: r.value, held: held).padding(.leading, c.ends.left).padding(.trailing, c.ends.right)
    }

    private var song: some View {
        ZStack {
            HStack(spacing: 8) {
                Art(cover: r.cover, size: 22)
                Text(r.title).font(.system(size: 13, weight: .medium)).lineLimit(1).id(r.title).transition(.opacity)
                Spacer(minLength: 0)
                if r.seconds > 0 { Text(clock(r.value * r.seconds)) }
            }
            .padding(.leading, 6)
            .frame(width: r.seconds > 0 ? c.ends.left - 18 : width - 12, alignment: .leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            if r.seconds > 0 {
                line
                Text("-" + clock(r.seconds.rounded(.down) - (r.value * r.seconds).rounded(.down))).padding(.trailing, 9).frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .font(.system(size: 13)).monospacedDigit()
        .animation(.easeOut(duration: 0.2), value: r.title)
    }

    private var jog: some View {
        HStack(spacing: 10) {
            Glyph(name: c.icon)
            Wheel(m: m, held: held)
        }
        .padding(.horizontal, 14)
    }

    // where a tap takes you
    @ViewBuilder private var app: some View {
        if let i = r.icons.last ?? nil { Image(nsImage: i.image).resizable().interpolation(.high).frame(width: 24, height: 24).id(r.ids.last).transition(.opacity).animation(.easeOut(duration: 0.2), value: r.ids.last) }
        else { Glyph(name: c.icon) }
    }

    @ViewBuilder private var picker: some View {
        if r.items.isEmpty { Text(r.title).font(.system(size: 13)).lineLimit(1).padding(.horizontal, 12) }
        else { Tabs(r: r, first: m.first(c), held: held, width: width, icon: c.id == AppBar.lastApp ? 24 : 16).background(glass ? .clear : .black) }
    }

    private func clock(_ s: Double) -> String {
        let n = Int(s), tail = String(format: "%02d", n % 60)
        return n >= 3600 ? String(format: "%d:%02d:", n / 3600, n / 60 % 60) + tail : "\(n / 60):" + tail   // podcasts get long
    }
}

// apple still ships its touch bar icons, so these are the real ones. asking by name gets you the sf symbol
// that replaced it. one extra "Template" on the end and you get the original, drawn for this exact size
struct Glyph: View {
    typealias Level = (value: Double, hushed: Bool)
    let name: String
    var level: Level?
    // one more wave for every third, and none at all when you can't hear anything
    static func speaker(_ l: Level) -> String { l.hushed || l.value < 0.005 ? "speaker.slash.fill" : "speaker.wave.\(l.value <= 1 / 3.0 ? 1 : l.value <= 2 / 3.0 ? 2 : 3).fill" }
    var body: some View {
        switch name {
        case "sun": Sun(size: 18, level: level?.value ?? 1)
        case "volume":
            // the widest one holds the space, so the speaker stays put while the waves come and go
            Image(systemName: "speaker.wave.3.fill").hidden()
                .overlay(alignment: .leading) { Image(systemName: Glyph.speaker(level ?? (1, false))).contentTransition(.symbolEffect(.replace)) }
                .font(.system(size: 16)).animation(.easeOut(duration: 0.15), value: Glyph.speaker(level ?? (1, false)))
        case "sun.full": Sun(size: 18)
        case "sun.small": Sun(size: 11)
        case _ where name.hasPrefix("NSTouchBar"): if let i = NSImage(named: name + "Template") ?? NSImage(named: name) { Image(nsImage: i).renderingMode(.template) }
        default: Image(systemName: name).font(.system(size: name.hasPrefix("chevron.compact") ? 22 : 17)).contentTransition(.symbolEffect(.replace))
        }
    }
}

// brightness is the one icon apple doesn't share
private struct Sun: View {
    let size: Double
    var level = 1.0   // the rays grow with it
    var body: some View {
        ZStack {
            let l = min(max(level, 0), 1), ray = size * (0.05 + 0.17 * l)
            Circle().frame(width: size * (0.32 + 0.06 * l))
            ForEach(0..<8, id: \.self) { i in
                Capsule().frame(width: size * 0.1, height: ray).offset(y: -size * 0.28 - ray / 2).opacity(0.5 + 0.5 * l).rotationEffect(.degrees(Double(i) * 45))
            }
        }
        .frame(width: size, height: size)
        .animation(.easeOut(duration: 0.12), value: level)
    }
}

private struct Art: View {
    let cover: Cover?
    let size: Double
    var body: some View {
        ZStack {
            if let c = cover {
                Image(nsImage: c.image).resizable().interpolation(.high).scaledToFill().frame(width: size, height: size).id(c.key).transition(.opacity)
            } else {
                Glyph(name: "music.note").scaleEffect(0.8)
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: 4, style: .continuous))
        .animation(.easeOut(duration: 0.2), value: cover)
    }
}

// thin line, square knob. the knob's as far as your finger's gone, so they move together
private struct Line: View {
    let value: Double
    let held: Bool
    @Environment(\.glass) private var glass
    var body: some View {
        GeometryReader { g in
            let x = g.size.width * min(max(value, 0), 1)
            let full = glass ? ink : .white, rest = glass ? Color.primary.opacity(0.25) : Color(0x7A7A7A)
            ZStack(alignment: .leading) {
                Capsule().fill(rest).frame(height: 4)
                Capsule().fill(full).frame(width: x, height: 4)
                RoundedRectangle(cornerRadius: 5, style: .continuous).fill(.white).frame(width: 22, height: 22)
                    .shadow(color: .black.opacity(0.4), radius: 2, y: 0.5)
                    .scaleEffect(held ? 1.12 : 1)
                    .offset(x: x - 11)
            }
            .frame(maxHeight: .infinity)
        }
        .animation(.spring(duration: 0.2, bounce: 0.3), value: held)
        .animation(held ? nil : .smooth(duration: 0.25), value: value)
    }
}

// little ruler that rolls under your finger
private struct Wheel: View {
    let m: Model
    let held: Bool
    @Environment(\.glass) private var glass
    var body: some View {
        let off = m.wheel * AppBar.size.width
        Canvas { ctx, s in
            let gap = 9.0, mid = s.width / 2
            var x = off.truncatingRemainder(dividingBy: gap) - gap
            var n = Int((-off / gap).rounded(.towardZero)) - 1
            while x < s.width + gap {
                let near = 1 - min(abs(x - mid) / mid, 1), h = n % 5 == 0 ? 16.0 : 9.0
                ctx.fill(Path(roundedRect: CGRect(x: x - 1, y: (s.height - h) / 2, width: 2, height: h), cornerRadius: 1),
                         with: .color((glass ? Color.primary : .white).opacity(near * (held ? 1 : 0.7))))
                x += gap; n += 1
            }
        }
        .frame(height: 20)
    }
}

// every tab's a key with its site's icon on it, and the one you're on opens up to show its name
private struct Tabs: View {
    let r: Reading
    let first: Int
    let held: Bool
    let width: Double
    var icon = 16.0
    @Environment(\.glass) private var glass

    var body: some View {
        let n = r.items.count, (show, gap, wide, rest) = AppBar.tabs(n, in: width - AppBar.inset(glass)), last = first + show   // the ends of the glass are round
        HStack(spacing: gap) {
            // by number, so the ones rolling out make room for the ones rolling in
            ForEach(first..<max(min(last, n), first), id: \.self) { i in
                let me = i == r.index
                HStack(spacing: 7) {
                    SiteBadge(icon: r.icons.indices.contains(i) ? r.icons[i] : nil, site: r.sites.indices.contains(i) ? r.sites[i] : "", title: r.items[i], size: icon)
                    if me { Text(r.items[i]).font(.system(size: 13)).lineLimit(1) }
                }
                .padding(.horizontal, me ? 9 : 0)
                .frame(width: me ? wide : rest, height: BarView.tall(glass) - (glass ? 6 : 0))
                .background(glass ? Color.primary.opacity(me ? (held ? 0.26 : 0.16) : 0) : me && held ? .held : .keycap)
                .clipShape(.rect(cornerRadius: glass ? 16 : 5.5, style: .continuous))
                .overlay { if me, !glass { RoundedRectangle(cornerRadius: 5.5, style: .continuous).strokeBorder(.white, lineWidth: 2) } }
                .transition(.opacity)
            }
        }
        .frame(width: width)
        .mask { LinearGradient(stops: [.init(color: .black.opacity(first > 0 ? 0.15 : 1), location: 0), .init(color: .black, location: 0.06),
                                       .init(color: .black, location: 0.94), .init(color: .black.opacity(last < n ? 0.15 : 1), location: 1)], startPoint: .leading, endPoint: .trailing) }
        .animation(.spring(duration: 0.2, bounce: 0.1), value: r.index)
        .animation(.spring(duration: 0.2, bounce: 0.1), value: first)
    }
}

// the site's own icon. until there is one, its first letter
struct SiteBadge: View {
    let icon: SiteIcon?
    let site: String, title: String
    var size = 16.0
    var body: some View {
        // #12 = slide 12. a number doesn't need a tile
        if site.hasPrefix("#"), Int(site.dropFirst()) != nil { Text(site.dropFirst()).font(.system(size: 13, weight: .medium)).monospacedDigit().fixedSize() }
        else { tile.frame(width: size, height: size).clipShape(.rect(cornerRadius: 3.5, style: .continuous)) }
    }

    @ViewBuilder private var tile: some View {
        if let icon {
            let plate: Color? = switch icon.back { case .none: nil; case .light: .white; case .dark: Color(0x3A3A3C) }
            Image(nsImage: icon.image).resizable().interpolation(.high).scaledToFit().padding(plate == nil ? 0 : 1.5).background(plate ?? .clear)
        } else {
            Text((site.isEmpty ? title : site).first.map { String($0).uppercased() } ?? "").font(.system(size: 11, weight: .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity).background(SiteBadge.color(site))
        }
    }

    // same site, same color, every time
    static func color(_ site: String) -> Color {
        guard !site.isEmpty else { return Color(0x6B6B6B) }
        let h = site.unicodeScalars.reduce(UInt32(5381)) { $0 &* 33 &+ $1.value }
        return Color(hue: Double(h % 360) / 360, saturation: 0.5, brightness: 0.55)
    }
}
