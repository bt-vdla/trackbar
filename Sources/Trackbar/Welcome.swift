import SwiftUI

// the first thing you see. a short tour that plays by itself until it needs you, then the one switch, try it for real, and how to change it
@Observable final class Welcome {
    enum Step: Int, CaseIterable { case hello, apps, look, access, play, yours }
    private(set) var step = Step.hello
    private(set) var steps = Step.allCases
    var progress = 0.0           // how full the little line is while it plays by itself
    var playing = false
    var rested = false
    var slid = false
    var lifted = false
    var practicing: Bool { isOpen && step == .play }
    @ObservationIgnored private(set) var forward = true
    @ObservationIgnored var hovering = false
    @ObservationIgnored let live: Model
    @ObservationIgnored let fake = Model()
    @ObservationIgnored private var window: NSWindow?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var t0 = 0.0
    @ObservationIgnored private var beat = 0
    @ObservationIgnored private var landed = 0.0
    @ObservationIgnored private var closing: NSObjectProtocol?

    init(_ live: Model) {
        self.live = live
        rewind()
    }

    var isOpen: Bool { window != nil }

    func open(_ s: Step = .hello) {
        if window == nil {
            let host = NSHostingController(rootView: WelcomeView(w: self))
            host.safeAreaRegions = []   // color goes right up behind the title bar
            let w = NSWindow(contentViewController: host)
            w.styleMask = [.titled, .closable, .fullSizeContentView]
            w.titlebarAppearsTransparent = true
            w.title = "Welcome to Trackbar"
            w.appearance = NSAppearance(named: .darkAqua)
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.setContentSize(WelcomeView.size)   // or it centers before it has a size
            w.center()
            window = w
            closing = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { [weak self] _ in self?.closed() }
        }
        hovering = false
        steps = Step.allCases.filter { $0 != .access || s == .access || !Settings.shared.ready }   // already on, so nothing to ask
        go(s)
        let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion || NSWorkspace.shared.isVoiceOverEnabled
        playing = s == .hello && !calm
        front()
    }

    func front() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    // you can't try it before the switch is on
    func can(_ s: Step) -> Bool { s.rawValue <= Step.access.rawValue || Settings.shared.ready }
    func turn(_ by: Int) {
        guard let i = steps.firstIndex(of: step), steps.indices.contains(i + by), can(steps[i + by]) else { return }
        take(steps[i + by])
    }
    // you turned the page yourself, so it stops doing it for you
    func take(_ s: Step) {
        playing = false
        go(s)
    }
    func close() { window?.close() }

    // fills the line, then turns the page. waits while your pointer's on it, and stops at the first page that needs you
    static let dwell = 7.2   // once through the fake finger
    @MainActor func run() async {
        let here = step
        while playing, step == here {
            try? await Task.sleep(for: .seconds(1.0 / 30))
            if Task.isCancelled { return }
            if !hovering { fill(1.0 / 30) }
        }
    }
    func fill(_ dt: Double) {
        progress += dt / Welcome.dwell
        guard progress >= 1, let i = steps.firstIndex(of: step), steps.indices.contains(i + 1) else { return }
        if steps[i + 1].rawValue > Step.look.rawValue { playing = false }
        go(steps[i + 1])
    }

    // the switch just went on
    func allowed() {
        guard isOpen else { return }
        if step == .access { go(.play); front() }
        steps.removeAll { $0 == .access }   // nothing to ask anymore
    }

    func go(_ s: Step) {
        if s == .access, !steps.contains(.access) { steps = Step.allCases }
        forward = s.rawValue >= step.rawValue
        progress = 0
        withAnimation(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.5, dampingFraction: 0.86)) { step = s }
        if s == .play { rested = false; slid = false; lifted = false }
        pause()
        if s == .hello { play() }
        if s == .apps { flick() }
        Settings.shared.changed()   // you get a bar to try even if the default one's off
    }

    // --- trying it. goes by your finger, since on a slider you stay on the one key ---
    func touched(_ on: Bool) {
        guard step == .play else { return }
        if on { rested = true; landed = live.x } else if slid { lifted = true }
    }
    func moved() {
        if step == .play, live.touching, abs(live.x - landed) > 0.05 { slid = true }
    }

    private func closed() {
        playing = false
        pause()
        if let c = closing { NotificationCenter.default.removeObserver(c) }
        closing = nil
        window = nil
        Settings.shared.welcomed = true
        Settings.shared.changed()
        NSApp.goBack()
    }

    // --- the fake finger. posed, so it never ticks or changes anything ---
    private func rewind() {
        fake.pose(.everywhere, ["Brightness": Reading(value: 0.8), "Volume": Reading(value: 0.35)], x: 0.12, hover: nil, grabbed: nil)
    }

    private func play() {
        pause()
        rewind()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            fake.pose(.everywhere, ["Brightness": Reading(value: 0.8), "Volume": Reading(value: 0.6)], x: Demo.volume, hover: 6, grabbed: 6)
            fake.visible = true
            return
        }
        t0 = now(); beat = 0
        let t = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in self?.frame() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // goes through the apps you've got
    static let apps: [AppBar] = Array([AppBar.dia, .whatsapp, .claude, .outlook, .music, .finder, .messages, .notes].filter { b in b.apps.contains { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil } }.prefix(5))
    private func flick() {
        var n = 0, r = Shot.sample
        func show() { fake.pose(Welcome.apps[n % Welcome.apps.count], r, x: 0.5, hover: nil, grabbed: nil); fake.visible = true; n += 1 }
        show()
        let sites = r["Tabs"]!.sites.map { "https://\($0)/" }
        Do.q.async { [fake] in
            let icons = SiteIcon.find(sites, in: "Dia/User Data")
            DispatchQueue.main.async { r["Tabs"]?.icons = icons; fake.readings["Tabs"]?.icons = icons }
        }
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let t = Timer(timeInterval: Welcome.dwell / Double(Welcome.apps.count), repeats: true) { _ in show() }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func pause() {
        timer?.invalidate(); timer = nil
        fake.letGo()
    }

    private func frame() {
        let t = now(), s = t - t0
        func ease(_ a: Double, _ b: Double, _ from: Double, _ to: Double) -> Double {
            let k = min(max((s - from) / (to - from), 0), 1)
            return a + (b - a) * k * k * (3 - 2 * k)
        }
        switch s {
        case ..<0.7: break
        case ..<5.4:
            if beat == 0 { beat = 1; fake.handle(.down(0.12), t) }
            fake.handle(.move(s < 2.5 ? ease(0.12, 0.97, 0.75, 2.4) : s < 3.7 ? ease(0.97, Demo.volume, 2.6, 3.4) : ease(Demo.volume, 0.9, 3.9, 4.8)), t)
        case ..<7.2: if beat == 1 { beat = 2; fake.handle(.up, t) }
        default: rewind(); t0 = t; beat = 0
        }
    }
}

// one thing a page: a picture of it, over a blurry copy of itself
struct WelcomeView: View {
    let w: Welcome
    @Environment(\.accessibilityReduceMotion) private var calm
    static let size = CGSize(width: 900, height: 640)
    private static let card = CGSize(width: 680, height: 340)

    var body: some View {
        ZStack {
            ZStack {
                room.id(w.step).transition(.opacity)
                Color.black.opacity(0.45)
            }
            .accessibilityHidden(true)
            VStack(spacing: 0) {
                Lines(w: w).padding(.top, 24)
                Spacer(minLength: 16)
                ZStack { page.id(w.step).transition(Turn(w: w, calm: calm)) }.frame(maxWidth: .infinity)
                Spacer(minLength: 16)
                controls
            }
            .padding(.horizontal, 32).padding(.bottom, 24)
        }
        .frame(width: WelcomeView.size.width, height: WelcomeView.size.height)
        .clipped()
        .ignoresSafeArea()
        .environment(\.colorScheme, .dark)
        .background { keys }
        .onHover { w.hovering = $0 }
        .task(id: w.playing ? w.step : nil) { await w.run() }
        .onChange(of: w.live.touching) { _, on in w.touched(on) }
        .onChange(of: w.live.x) { w.moved() }
    }

    private var page: some View {
        VStack(spacing: 24) {
            picture
            VStack(spacing: 8) {
                Text(w.title).font(.system(size: 28, weight: .bold)).foregroundStyle(.white).accessibilityAddTraits(.isHeader)
                Text(w.words).font(.system(size: 15)).lineSpacing(3).foregroundStyle(.white.opacity(0.8))
                    .multilineTextAlignment(.center).frame(width: 540).frame(minHeight: 44, alignment: .top)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder private var picture: some View {
        switch w.step {
        case .hello:
            card {
                VStack(spacing: 26) {
                    bar
                    PadView(m: w.fake).frame(width: 240, height: 145)
                }
                .padding(.top, 10)
            }
        case .apps:
            card {
                VStack(spacing: 0) {
                    Spacer()
                    AppName(bar: w.fake.bar)
                    Spacer()
                    bar.padding(.bottom, 22)
                }
            }
        case .look: HStack(spacing: 20) { look("Touch Bar", false); look("Glass", true) }.frame(height: WelcomeView.card.height)
        case .access: card { Switch() }
        case .play:
            card {
                HStack(spacing: 44) {
                    PadView(m: w.live).frame(width: 240, height: 145).scaleEffect(1.2).frame(width: 280, height: 170).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 18) {
                        check("Rest a finger", w.rested)
                        check("Slide", w.slid)
                        check("Lift", w.lifted)
                    }
                }
            }
        case .yours: card { YoursPicture() }
        }
    }

    private func card(@ViewBuilder _ what: () -> some View) -> some View {
        ZStack { room; what() }
            .frame(width: WelcomeView.card.width, height: WelcomeView.card.height)
            .clipShape(.rect(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.45), radius: 30, y: 18)
    }

    private var bar: some View {
        BarView(m: w.fake).frame(width: BarView.window.width, height: 84).scaleEffect(0.62).frame(width: 640, height: 54).accessibilityHidden(true)
    }

    // the color of the page. same one behind the picture and behind everything
    @ViewBuilder private var room: some View {
        switch w.step {
        case .hello: Paint(0x2B3A8F, 0x7A3FA0, 0xE0705A)
        case .apps: Glow(bar: w.fake.bar)
        case .look: Paint(0x3A7BD5, 0x8E54C9, 0xF08A5D)
        case .access: Paint(0x12445C, 0x1F7A78, 0x4FA06A)
        case .play: Paint(0x6E2A5E, 0xB8434A, 0xD07B3C)
        case .yours: Paint(0x123A5E, 0x2478B5, 0x58AFCB)
        }
    }

    private func look(_ name: String, _ glass: Bool) -> some View {
        let on = Settings.shared.glass == glass
        return Button { w.playing = false; Settings.shared.glass = glass } label: {
            VStack(spacing: 16) {
                LookPicture(glass: glass, size: CGSize(width: 330, height: 260), scale: 0.95)
                    .clipShape(.rect(cornerRadius: 20, style: .continuous))
                    .shadow(color: .black.opacity(0.45), radius: 30, y: 18)
                HStack(spacing: 8) {
                    Image(systemName: on ? "checkmark.circle.fill" : "circle").contentTransition(.symbolEffect(.replace))
                    Text(name)
                }
                .font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(calm ? nil : .snappy, value: on)
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func check(_ what: String, _ done: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 22, weight: .medium)).contentTransition(.symbolEffect(.replace))
            Text(what).font(.system(size: 19, weight: .semibold))
        }
        .foregroundStyle(.white)
        .animation(.snappy, value: done)
        .accessibilityElement(children: .ignore).accessibilityLabel(what).accessibilityValue(done ? "Done" : "Not yet")
    }

    private var controls: some View {
        HStack {
            if w.step != w.steps.first { Button("Back") { w.turn(-1) }.buttonStyle(Pill()) }
            Spacer()
            switch w.step {
            case .access: big("Open Settings") { w.playing = false; SetupView.openAccess() }
            case .play where !w.lifted: Button("Skip") { w.turn(1) }.buttonStyle(Pill())
            case .yours: big("Done") { w.close() }
            default: big("Continue") { w.turn(1) }
            }
        }
        .frame(width: WelcomeView.card.width, height: 40)
    }
    private func big(_ s: String, _ go: @escaping () -> Void) -> some View {
        Button(s, action: go).buttonStyle(Pill(main: true)).keyboardShortcut(.defaultAction)
    }

    // arrows turn the page, esc closes it
    private var keys: some View {
        ZStack {
            Button("Back") { w.turn(-1) }.keyboardShortcut(.leftArrow, modifiers: [])
            Button("Next") { w.turn(1) }.keyboardShortcut(.rightArrow, modifiers: [])
            Button("Close") { w.close() }.keyboardShortcut(.cancelAction)
        }
        .opacity(0).accessibilityHidden(true)
    }
}

extension Welcome {
    private var edge: String { Settings.shared.bottom ? "bottom" : "top" }

    var title: String { title(step) }
    func title(_ s: Step) -> String {
        switch s {
        case .hello: "Your trackpad has a touch bar now"
        case .apps: "It knows what app you're in"
        case .look: "Pick a look"
        case .access: "One switch and you're in"
        case .play: lifted ? "You've got it" : "Now you try"
        case .yours: "Make it yours"
        }
    }

    var words: String {
        switch step {
        case .hello: "Slide along the \(edge) edge and feel a tick for every button. Its name shows up right above it, so there are no icons to learn."
        case .apps: "Tabs in your browser, chats in WhatsApp, replies in Outlook. Apps without a bar of their own get your music and Mission Control."
        case .look: "The black one from the old MacBook Pro, or Liquid Glass that goes light and dark with your Mac. You can switch whenever you like."
        case .access: "macOS calls it Accessibility. It's how Trackbar keeps your cursor still while you slide. Nothing you do gets recorded or sent anywhere."
        case .play: lifted ? "Tap to press a button. Rest on a slider for a moment, then slide to change it."
                           : "Use the \(edge) edge of your trackpad. Watch the bottom of your screen."
        case .yours: "Open Trackbar from your apps whenever you want to change something. There's a page for every app, so you can move keys around or add your own."
        }
    }
}

// the system's go gray when you're off in System Settings, right when you need to read them
private struct Pill: ButtonStyle {
    var main = false
    func makeBody(configuration c: Configuration) -> some View {
        let label = c.label.font(.system(size: 15, weight: .semibold)).padding(.horizontal, 22).frame(minWidth: main ? 124 : 88, minHeight: 40).contentShape(.capsule)
        Group { if main { label.foregroundStyle(.black).background(.white, in: .capsule) } else { label.foregroundStyle(.white).glassEffect(.regular.interactive(), in: .capsule) } }
            .scaleEffect(c.isPressed ? 0.96 : 1).animation(.easeOut(duration: 0.12), value: c.isPressed)
    }
}

// slides in from the side you're headed and out the other. asks which way as it goes, since you might've turned around
private struct Turn: Transition {
    let w: Welcome
    let calm: Bool
    func body(content: Content, phase: TransitionPhase) -> some View {
        let way: Double = calm ? 0 : phase == .willAppear ? 70 : phase == .didDisappear ? -70 : 0, there = phase.isIdentity
        content.offset(x: way * (w.forward ? 1 : -1)).scaleEffect(there || calm ? 1 : 0.97).blur(radius: there || calm ? 0 : 10).opacity(there ? 1 : 0)
    }
}

// a line for every page. the one you're on fills up as it plays
private struct Lines: View {
    let w: Welcome
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        let at = w.steps.firstIndex(of: w.step) ?? 0
        HStack(spacing: 6) {
            ForEach(Array(w.steps.enumerated()), id: \.element) { i, s in
                let full = i < at ? 1 : i > at ? 0 : w.playing ? w.progress : 1, wide = i == at ? 56.0 : 28
                Button { w.take(s) } label: {
                    Capsule().fill(.white.opacity(0.25)).overlay(alignment: .leading) { Capsule().fill(.white).frame(width: wide * full) }
                        .clipShape(.capsule).frame(width: wide, height: 4).padding(.vertical, 10).contentShape(.rect)
                }
                .buttonStyle(.plain)
                .disabled(!w.can(s))
                .help(w.title(s))
                .accessibilityLabel(w.title(s))
                .accessibilityAddTraits(i == at ? .isSelected : [])
            }
        }
        .animation(calm ? nil : .spring(response: 0.45, dampingFraction: 0.8), value: w.step)
    }
}

// three colors run together
private struct Paint: View {
    let a: Color, b: Color, c: Color
    init(_ a: UInt32, _ b: UInt32, _ c: UInt32) { self.init(Color(a), Color(b), Color(c)) }
    init(_ a: Color, _ b: Color, _ c: Color) { self.a = a; self.b = b; self.c = c }
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [[0, 0], [0.5, 0], [1, 0], [0, 0.5], [0.6, 0.4], [1, 0.5], [0, 1], [0.5, 1], [1, 1]], colors: [a, a, b, a, b, c, b, c, c])
    }
}

// the same, in an app's own color
private struct Glow: View {
    let bar: AppBar
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        Paint(tone(-0.04, 0.32), tone(0, 0.55), tone(0.04, 0.72)).animation(calm ? nil : .easeInOut(duration: 0.5), value: bar.id)
    }

    private func tone(_ turn: Double, _ light: Double) -> Color {
        let (h, s) = Glow.of(bar)
        return Color(hue: (h + turn + 1).truncatingRemainder(dividingBy: 1), saturation: s, brightness: light)
    }

    // the icon's average color, going by the colorful bits. most of them have a lot of white in the middle
    private static var kept: [String: (Double, Double)] = [:]
    static func of(_ b: AppBar) -> (Double, Double) {
        if let k = kept[b.id] { return k }
        var px = [UInt8](repeating: 0, count: 32 * 32 * 4), r = CGRect(x: 0, y: 0, width: 32, height: 32), sum = SIMD3<Double>.zero, all = 0.0
        let drew = px.withUnsafeMutableBytes { p -> Bool in
            guard let u = b.url, let cg = NSWorkspace.shared.icon(forFile: u.path).cgImage(forProposedRect: &r, context: nil, hints: nil),
                  let c = CGContext(data: p.baseAddress, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 128, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            c.draw(cg, in: CGRect(x: 0, y: 0, width: 32, height: 32))
            return true
        }
        for i in stride(from: 0, to: px.count, by: 4) where drew {
            let v = SIMD3(Double(px[i]), Double(px[i + 1]), Double(px[i + 2])) / 255, w = v.max() - v.min()
            sum += v * w * w; all += w * w
        }
        let c = sum / max(all, 0.001)
        guard all > 1 else { kept[b.id] = (0.62, 0.15); return (0.62, 0.15) }   // a gray one
        let n = NSColor(srgbRed: c.x, green: c.y, blue: c.z, alpha: 1)
        kept[b.id] = (n.hueComponent, min(max(n.saturationComponent, 0.5), 0.8))
        return kept[b.id]!
    }
}

private struct AppName: View {
    let bar: AppBar
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        ZStack {
            VStack(spacing: 12) {
                if let u = bar.url { Image(nsImage: NSWorkspace.shared.icon(forFile: u.path)).resizable().frame(width: 104, height: 104).shadow(color: .black.opacity(0.3), radius: 18, y: 10) }
                Text(bar.name).font(.system(size: 22, weight: .semibold)).foregroundStyle(.white)
            }
            .id(bar.id).transition(.blurReplace)
        }
        .animation(calm ? nil : .smooth(duration: 0.4), value: bar.id)
        .accessibilityHidden(true)
    }
}

// what you're looking for in System Settings
private struct Switch: View {
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        HStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 44, height: 44)
            Text("Trackbar").font(.system(size: 17, weight: .semibold))
            Spacer()
            Toggle("Trackbar", isOn: .constant(on)).labelsHidden().toggleStyle(.switch).controlSize(.large)
        }
        .padding(.horizontal, 20)
        .frame(width: 340, height: 76)
        .background(Color(nsColor: .windowBackgroundColor).opacity(0.85), in: .rect(cornerRadius: 20))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            if calm { on = true; return }
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(on ? 2 : 1))
                withAnimation { on.toggle() }
            }
        }
    }
}

// what you're looking for in your apps
private struct YoursPicture: View {
    var body: some View {
        VStack(spacing: 14) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 150, height: 150).shadow(color: .black.opacity(0.25), radius: 20, y: 10)
            Text("Trackbar").font(.system(size: 20, weight: .medium)).foregroundStyle(.white)
        }
        .accessibilityHidden(true)
    }
}
