import SwiftUI

// the first thing you see. what it does, the one switch, try it for real, then where it lives
@Observable final class Welcome {
    enum Step: Int, CaseIterable { case hello, access, play, menu }
    private(set) var step = Step.hello
    var rested = false
    var slid = false
    var lifted = false
    var icon: CGRect?            // where our menu bar icon is, if you can see it
    @ObservationIgnored let live: Model
    @ObservationIgnored let fake = Model()
    @ObservationIgnored private var window: NSWindow?
    @ObservationIgnored private var arrow: Panel?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var looking: Timer?
    @ObservationIgnored private var t0 = 0.0
    @ObservationIgnored private var beat = 0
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
            w.titleVisibility = .hidden
            w.isMovableByWindowBackground = true
            w.isReleasedWhenClosed = false
            w.setContentSize(WelcomeView.size)   // or it centers before it has a size
            w.center()
            window = w
            closing = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { [weak self] _ in self?.closed() }
        }
        go(s)
        front()
    }

    func front() {
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func next() {
        switch step {
        case .hello: go(Settings.shared.ready ? .play : .access)
        case .access: go(.play)
        case .play: go(.menu)
        case .menu: window?.close()
        }
    }

    // the switch just went on
    func allowed() {
        guard isOpen, step == .access else { return }
        go(.play)
        front()
    }

    func go(_ s: Step) {
        step = s
        if s == .play { rested = false; slid = false; lifted = false }
        s == .hello ? play() : pause()
        s == .menu ? point() : unpoint()
    }

    private func closed() {
        pause(); unpoint()
        if let c = closing { NotificationCenter.default.removeObserver(c) }
        closing = nil
        window = nil
        Settings.shared.welcomed = true
    }

    // --- the fake finger. posed, so it never ticks or changes anything ---
    private func rewind() {
        fake.pose(.everywhere, ["Brightness": Reading(value: 0.8), "Volume": Reading(value: 0.35)], x: 0.12, hover: nil, grabbed: nil)
    }

    private func play() {
        pause()
        rewind()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
            fake.pose(.everywhere, ["Brightness": Reading(value: 0.8), "Volume": Reading(value: 0.6)], x: 0.42, hover: 1, grabbed: 1)
            fake.visible = true
            return
        }
        t0 = now(); beat = 0
        let t = Timer(timeInterval: 1 / 60, repeats: true) { [weak self] _ in self?.frame() }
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
            fake.handle(.move(s < 2.5 ? ease(0.12, 0.88, 0.75, 2.4) : s < 3.7 ? ease(0.88, 0.38, 2.6, 3.4) : ease(0.38, 0.5, 3.9, 4.8)), t)
        case ..<7.2: if beat == 1 { beat = 2; fake.handle(.up, t) }
        default: rewind(); t0 = t; beat = 0
        }
    }

    // --- a little sign under the real icon ---
    // keeps looking, since the icon takes a moment to land and can come and go
    private func point() {
        look()
        looking = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.look() }
    }
    private func look() {
        let i = Welcome.find()
        guard i != icon || (i != nil && arrow?.isVisible != true) else { return }
        icon = i
        guard let i, let s = NSScreen.screens.first(where: { $0.frame.intersects(i) }) else { arrow?.orderOut(nil); return }
        let p = arrow ?? Panel(Sign(), size: CGSize(width: 190, height: 70))
        arrow = p
        p.setFrameOrigin(CGPoint(x: min(i.midX - 95, s.frame.maxX - 190), y: i.minY - 72))
        p.orderFrontRegardless()
    }
    func unpoint() {
        looking?.invalidate(); looking = nil
        arrow?.orderOut(nil)
    }

    // nil if it's hidden, like when there's no room next to the notch
    private static func find() -> CGRect? {
        NSApp.windows.first { $0.className.contains("StatusBar") && $0.isVisible && $0.occlusionState.contains(.visible) && $0.frame.width > 4 && $0.frame.height > 4 }?.frame
    }
}

private struct Sign: View {
    @State private var up = false
    @Environment(\.accessibilityReduceMotion) private var calm
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold))
            Text("I live up here").font(.system(size: 13, weight: .semibold))
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
        .glassEffect(lens, in: .rect(cornerRadius: 16))
        .offset(y: up ? -2 : 4)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { if !calm { withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) { up = true } } }
    }
}

struct WelcomeView: View {
    let w: Welcome
    @Environment(\.accessibilityReduceMotion) private var calm
    static let size = CGSize(width: 580, height: 535)

    var body: some View {
        VStack(spacing: 0) {
            stage
                .frame(width: WelcomeView.size.width, height: 300)
                .background { Sky() }
                .clipped()
            VStack(spacing: 10) {
                Text(title).font(.system(size: 26, weight: .bold))
                Text(words).font(.system(size: 14)).foregroundStyle(.secondary).lineSpacing(2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                buttons
                HStack(spacing: 7) {
                    ForEach(Welcome.Step.allCases, id: \.self) { s in
                        Capsule().fill(.primary.opacity(s == w.step ? 0.7 : 0.18)).frame(width: s == w.step ? 18 : 6, height: 6)
                    }
                }
                .padding(.top, 8)
                .accessibilityElement().accessibilityLabel("Step \(w.step.rawValue + 1) of \(Welcome.Step.allCases.count)")
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 60).padding(.top, 26).padding(.bottom, 22)
        }
        .frame(width: WelcomeView.size.width, height: WelcomeView.size.height)
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea()
        .animation(calm ? nil : .smooth(duration: 0.4), value: w.step)
        .onChange(of: w.live.touching) { _, on in
            guard w.step == .play else { return }
            if on { w.rested = true } else if w.slid { w.lifted = true }
        }
        .onChange(of: w.live.hover) { was, new in
            if w.step == .play, w.live.touching, was != nil, new != nil { w.rested = true; w.slid = true }
        }
    }

    private var edge: String { Settings.shared.bottom ? "bottom" : "top" }

    private var title: String {
        switch w.step {
        case .hello: "Your trackpad has a touch bar now"
        case .access: "One switch and you're in"
        case .play: w.lifted ? "You've got it" : "Now you try"
        case .menu: "It lives in your menu bar"
        }
    }

    private var words: String {
        switch w.step {
        case .hello: "Slide along the \(edge) edge and feel a tick for every button. It changes with the app you're in, then gets out of the way."
        case .access: "macOS calls it Accessibility. It's how Trackbar keeps your cursor still while you slide. Nothing you do gets recorded or sent anywhere."
        case .play: w.lifted ? "Tap to press a button. Rest on a slider for a moment, then slide to change it."
                             : "Use the \(edge) edge of your trackpad. Watch the bottom of your screen."
        case .menu: w.icon == nil ? "Click its icon for settings. If you can't see it, your menu bar's full, so quit something up there to make room."
                                  : "Click its icon to swap edges, change how strong the ticks feel, or turn it off for an app."
        }
    }

    @ViewBuilder private var stage: some View {
        switch w.step {
        case .hello:
            VStack(spacing: 18) {
                BarView(m: w.fake).frame(width: AppBar.size.width, height: 90).scaleEffect(0.82).frame(width: 520, height: 80)
                PadView(m: w.fake).frame(width: 240, height: 145)
            }
            .padding(.top, 14)
            .accessibilityHidden(true)
            .transition(.blurReplace)
        case .access: Switch().transition(.blurReplace)
        case .play:
            HStack(spacing: 34) {
                PadView(m: w.live).frame(width: 240, height: 145).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 16) {
                    check("Rest a finger", w.rested)
                    check("Slide", w.slid)
                    check("Lift", w.lifted)
                }
            }
            .padding(.top, 10)
            .transition(.blurReplace)
        case .menu: MenuPicture().transition(.blurReplace)
        }
    }

    private func check(_ what: String, _ done: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: done ? "checkmark.circle.fill" : "circle").font(.system(size: 20, weight: .medium))
                .contentTransition(.symbolEffect(.replace)).opacity(done ? 1 : 0.45)
            Text(what).font(.system(size: 17, weight: .semibold))
        }
        .foregroundStyle(ink)
        .animation(.snappy, value: done)
        .accessibilityElement(children: .ignore).accessibilityLabel(what).accessibilityValue(done ? "Done" : "Not yet")
    }

    private var buttons: some View {
        HStack(spacing: 12) {
            switch w.step {
            case .hello: big("Continue") { w.next() }
            case .access: big("Open Settings") { SetupView.openAccess() }
            case .play: if w.lifted { big("Continue") { w.next() } } else { Button("Skip") { w.next() }.controlSize(.extraLarge) }
            case .menu: big("Done") { w.next() }
            }
        }
        .frame(height: 40)
    }

    private func big(_ s: String, _ go: @escaping () -> Void) -> some View {
        Button(action: go) { Text(s).frame(minWidth: 120) }.buttonStyle(.glassProminent).controlSize(.extraLarge).keyboardShortcut(.defaultAction)
    }
}

// soft color behind the glass, so there's something to bend
private struct Sky: View {
    @Environment(\.colorScheme) private var look
    var body: some View {
        let dark = look == .dark
        ZStack {
            LinearGradient(colors: dark ? [Color(red: 0.08, green: 0.1, blue: 0.25), Color(red: 0.4, green: 0.16, blue: 0.4), Color(red: 0.75, green: 0.35, blue: 0.3)]
                                        : [Color(red: 0.55, green: 0.76, blue: 0.95), Color(red: 0.93, green: 0.8, blue: 0.85), Color(red: 0.98, green: 0.7, blue: 0.5)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Circle().fill(.white.opacity(dark ? 0.12 : 0.45)).frame(width: 190).offset(x: -190, y: 70)
            Circle().fill(.orange.opacity(0.5)).frame(width: 150).offset(x: 60, y: 130)
            Circle().fill(.blue.opacity(0.35)).frame(width: 210).offset(x: 220, y: -40)
        }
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

// a corner of the menu bar with the settings hanging off it
private struct MenuPicture: View {
    var body: some View {
        VStack(alignment: .trailing, spacing: 10) {
            HStack(spacing: 16) {
                Image(systemName: TrackbarApp.icon).foregroundStyle(.white)
                    .padding(.horizontal, 9).padding(.vertical, 4).background(.tint, in: .capsule)
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Image(systemName: "switch.2")
                Text("9:41").fontWeight(.medium)
            }
            .font(.system(size: 14))
            .padding(.horizontal, 14).frame(height: 36)
            .glassEffect(lens, in: .capsule)
            VStack(alignment: .leading, spacing: 14) {
                row("rectangle.topthird.inset.filled", "Top or bottom edge")
                row("hand.tap.fill", "How strong the ticks feel")
                row("square.grid.2x2.fill", "Which apps get a bar")
                row("questionmark.circle.fill", "This guide again")
            }
            .padding(18)
            .frame(width: 270, alignment: .leading)
            .glassEffect(lens, in: .rect(cornerRadius: 20))
        }
        .foregroundStyle(ink)
        .padding(.top, 14)
        .accessibilityHidden(true)
    }
    private func row(_ icon: String, _ what: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 15)).frame(width: 22)
            Text(what).font(.system(size: 14, weight: .medium))
        }
    }
}
