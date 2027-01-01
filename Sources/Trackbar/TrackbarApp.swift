import SwiftUI
import ServiceManagement
import Carbon.HIToolbox

@main
enum Main {
    @MainActor static func main() {
        let a = CommandLine.arguments
        if a.contains("--check") { exit(Check.run() ? 0 : 1) }
        if let i = a.firstIndex(of: "--shot"), a.count > i + 1 { Shot.run(a[i + 1], a.count > i + 2 ? a[i + 2] : "finder") }
        #if DEBUG   // or anything on your Mac could read your tabs and sheets through us
        if let i = a.firstIndex(of: "--ask"), a.count > i + 1 { exit(Check.ask(a[i + 1], pick: a.count > i + 2 ? Int(a[i + 2]) : nil) ? 0 : 1) }
        if let i = a.firstIndex(of: "--live"), a.count > i + 1 { DispatchQueue.global().async { Check.live(a[i + 1]) }; NSApplication.shared.setActivationPolicy(.prohibited); RunLoop.main.run() }
        if a.contains("--next") { Check.next(); exit(0) }
        #endif
        if a.contains("--demo") { Demo.run() }
        TrackbarApp.main()
    }
}

struct TrackbarApp: App {
    static let icon = "rectangle.topthird.inset.filled"
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate
    // nothing to see in here, but this is where copy, paste and close come from
    var body: some Scene {
        SwiftUI.Settings { EmptyView() }.commands {
            CommandGroup(replacing: .appSettings) { Button("Settings…") { delegate.settings.open() }.keyboardShortcut(",") }
            CommandGroup(replacing: .appTermination) { Button("Quit Trackbar") { NSApp.quit() }.keyboardShortcut("q") }
        }
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = Model()
    lazy var film = Film(model)
    lazy var welcome = Welcome(model)
    lazy var settings = SettingsWindow(film: film, live: model, help: { [welcome] in welcome.open() })
    private var stuck = false   // wrong folder or no trackpad, nothing else to do
    private var panel: Panel?
    private var setup: NSWindow?
    private var away = false
    private var sign: NSStatusItem?
    private var spot: Panel?
    private var muted = false
    private var talking: String?   // the app in front, if you're on a call in it
    private var quiet = 0          // how many times in a row it's looked like you're not

    func applicationDidFinishLaunching(_ n: Notification) {
        NSApp.setActivationPolicy(.accessory)
        // two of us would fight over the cursor
        if let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).count > 1 { return NSApp.terminate(nil) }
        // don't leave without giving you your mic back
        Call.tell = { [weak self] in self?.model.call($0, muted: $1); self?.show(muted: $1); self?.listenIn() }
        Do.strip.async { Call.begin() }
        NotificationCenter.default.addObserver(forName: NSApplication.willTerminateNotification, object: nil, queue: nil) { _ in Do.strip.sync { Call.free() } }
        // straight off the disk image macOS runs a throwaway copy, and Accessibility won't stick to that
        let home = Bundle.main.bundlePath
        if home.hasPrefix("/Volumes/") || home.contains("/AppTranslocation/") { stuck = true; return ask(.move) }
        let pad = Trackpad.shared
        // did you open it, or did your Mac just start? --login = act like it did
        let e = NSAppleEventManager.shared().currentAppleEvent
        let login = CommandLine.arguments.contains("--login") || e?.eventID == kAEOpenApplication && e?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
        if pad.open() { return start(login) }
        // a magic trackpad can take a while to wake up
        stuck = true
        if !login { ask(.trackpad) }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
            guard pad.open() else { return }
            t.invalidate()
            self?.stuck = false
            self?.setup?.close()
            self?.start(login)
        }
    }

    private func start(_ login: Bool) {
        Motor.shared.open(Trackpad.shared.id)
        let p = Panel(BarView(m: model).padding(.bottom, 16), size: BarView.window)
        panel = p
        model.onShow = { [weak self] in p.present($0); self?.place() }

        Settings.shared.changed = { [weak self] in self?.follow() }
        Settings.shared.open = { [weak self] in _ = self?.applicationShouldHandleReopen(NSApp, hasVisibleWindows: false) }
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.follow(); self?.listenIn() }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.listenIn() }.tolerance = 0.5
        Settings.shared.apply()
        Cover.arrived = { [model] in if model.visible { model.refresh() } }
        naps()

        Do.learnKeys()
        DistributedNotificationCenter.default().addObserver(forName: .init(kTISNotifySelectedKeyboardInputSourceChanged as String), object: nil, queue: .main) { _ in Do.learnKeys() }

        f1()
        begin()
        // starts with your Mac. just the once, so if you turn that off it stays off
        if Bundle.main.bundlePath.contains("/Applications/"), !UserDefaults.standard.bool(forKey: "login") {
            UserDefaults.standard.set(true, forKey: "login")
            try? SMAppService.mainApp.register()
        }
        // --welcome yours, to jump to a page
        let a = CommandLine.arguments
        if let i = a.firstIndex(of: "--welcome") {
            let page = a.count > i + 1 ? ["apps": Welcome.Step.apps, "look": .look, "access": .access, "play": .play, "yours": .yours][a[i + 1]] : nil
            DispatchQueue.main.async { self.welcome.open(page ?? .hello) }
        } else if !Settings.shared.welcomed { DispatchQueue.main.async { self.welcome.open() } }
        // you opened it yourself, so there's something you want to change
        else if !login, Settings.shared.ready { DispatchQueue.main.async { self.settings.open() } }
    }

    // opened again while it's already running
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows: Bool) -> Bool {
        if welcome.isOpen { welcome.front() }
        else if stuck, let setup { setup.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
        else if stuck { ask(.trackpad) }
        else if !Settings.shared.ready { settings.open(at: SettingsWindow.permissions) }
        else { settings.open() }
        return false
    }

    // nothing in the menu bar, unless you're muted. so you know even when the bar's gone
    private func show(muted on: Bool) {
        muted = on
        if on, sign == nil {
            let i = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
            i.autosaveName = "Muted"   // stays wherever you drag it
            i.button?.image = AppDelegate.red
            i.button?.toolTip = "You're muted. Click to unmute"
            i.button?.setAccessibilityLabel("You're muted. Unmute")
            i.button?.target = self
            i.button?.action = #selector(unmute)
            sign = i
            for n in [NSWindow.didChangeOcclusionStateNotification, NSWindow.didMoveNotification, NSWindow.didChangeScreenNotification] { NotificationCenter.default.addObserver(forName: n, object: i.button?.window, queue: .main) { [weak self] _ in self?.place() } }
            NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { [weak self] _ in self?.place() }
        }
        // hiding it makes macOS forget where you put it
        let k = "NSStatusItem Preferred Position Muted", at = UserDefaults.standard.object(forKey: k)
        sign?.isVisible = on
        if !on, let at { UserDefaults.standard.set(at, forKey: k) }
        place()
    }
    // no room up there, or you're in full screen? then it's a little mic down where the bar goes
    private func place() {
        guard muted || spot != nil else { return }
        // it needs a moment to find its spot
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [self] in
            // no room = macOS parks it off the screen
            let w = sign?.button?.window, seen = w?.screen != nil && w?.occlusionState.contains(.visible) == true, on = muted && !seen && !model.visible
            guard on || spot != nil else { return }
            let p = spot ?? Panel(Image(nsImage: AppDelegate.red).frame(width: 36, height: 36).background(.black, in: .circle).accessibilityLabel("You're muted"), size: CGSize(width: 60, height: 60))
            spot = p
            p.present(on)
        }
    }
    @objc private func unmute() { Do.strip.async { Call.muted = false } }
    static let red: NSImage = {
        let i = NSImage(systemSymbolName: "mic.slash.fill", accessibilityDescription: nil)!.withSymbolConfiguration(.init(pointSize: 14, weight: .semibold).applying(.init(paletteColors: [.systemRed])))!
        i.isTemplate = false   // or the menu bar paints it white
        return i
    }()

    // on a call in the app you're in? then it gets its call bar
    private func listenIn() {
        guard !away, let id = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, let b = Settings.shared.bars.first(where: { $0.apps.contains(id) }), b.talks else { return }
        Do.q.async { [weak self] in
            let on = Call.here(id)
            DispatchQueue.main.async {
                // the keys never swap while you're looking at them. next time, then
                guard let self, NSWorkspace.shared.frontmostApplication?.bundleIdentifier == id, !self.model.touching, !self.model.visible else { return }
                self.quiet = on ? 0 : self.quiet + 1
                let new = on ? id : self.talking == id && self.quiet < 3 ? id : nil   // everyone goes quiet for a moment
                if new != self.talking { self.talking = new; self.follow() }
            }
        }
    }

    // the bar follows whatever app's in front
    private func follow() {
        let s = Settings.shared, front = NSWorkspace.shared.frontmostApplication, id = front?.bundleIdentifier
        let trying = id == Bundle.main.bundleIdentifier ? welcome.practicing ? s.bars.first : s.onCall ? s.trying.flatMap { s.calls[$0] } ?? s.bars.first { $0.id == s.trying } : s.bars.first { $0.id == s.trying } : nil
        // settings still wants to know which bar it'd be when it's off
        let usual = AppBar.for(id, in: s.bars, off: [])
        let bar = trying ?? (id != nil && id == talking ? usual.flatMap { s.calls[$0.id] } : nil) ?? usual, on = !away && (trying != nil || bar.map { !s.off.contains($0.id) } ?? false)
        if !away, let bar { model.use(bar); model.front = front }
        // having a look at an app isn't going there
        if let id { if model.peeking == nil { Recent.moved(to: id) }; Do.q.async { Next.moved(to: id) } }
        if !away { model.prime() }
        let edge = on ? Float(1 - s.strip) : 2   // 2 = no strip at all
        Trackpad.shared.lock.with { Trackpad.shared.strip.edge = edge }
        if !on { model.letGo() }
    }

    // no strip on the lock screen, or while someone else is logged in
    private func naps() {
        func on(_ c: NotificationCenter, _ n: String, _ gone: Bool) {
            c.addObserver(forName: .init(n), object: nil, queue: .main) { [weak self] _ in self?.away = gone; self?.follow() }
        }
        let ws = NSWorkspace.shared.notificationCenter, all = DistributedNotificationCenter.default()
        on(all, "com.apple.screenIsLocked", true); on(all, "com.apple.screenIsUnlocked", false)
        on(ws, NSWorkspace.sessionDidResignActiveNotification.rawValue, true); on(ws, NSWorkspace.sessionDidBecomeActiveNotification.rawValue, false)
        ws.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [model] _ in model.letGo() }
    }

    // nothing listens to the strip until the cursor hold works, or you'd be clicking stuff under it
    private func begin() {
        guard CursorHold.shared.start() else {
            // the welcome asks for it itself
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): false] as CFDictionary)   // gets us into the list
            if welcome.isOpen { welcome.take(.access) } else if Settings.shared.welcomed { settings.open(at: SettingsWindow.permissions) }
            Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] t in
                guard AXIsProcessTrusted(), CursorHold.shared.start() else { return }
                t.invalidate()
                self?.setup?.close()
                self?.listen()
                self?.welcome.allowed()
            }
            return
        }
        listen()
    }

    private func listen() {
        Settings.shared.ready = true
        Trackpad.shared.onEvent = { [model] e, t, f in model.handle(e, t, force: f) }
        CursorHold.shared.onPress = { [model] in model.press() }
        CursorHold.shared.onLost = { [weak self] in
            Trackpad.shared.onEvent = nil
            Settings.shared.ready = false
            self?.model.letGo()
            self?.begin()
        }
        // macOS doesn't always say when the switch gets turned off
        Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { t in
            guard !AXIsProcessTrusted() else { return }
            t.invalidate()
            CursorHold.shared.stop()
        }
    }

    private func ask(_ need: SetupView.Need) {
        setup?.close()
        let w = NSWindow(contentViewController: NSHostingController(rootView: SetupView(need: need)))
        w.styleMask = [.titled, .closable, .fullSizeContentView]
        w.titlebarAppearsTransparent = true
        w.title = "Trackbar"
        w.titleVisibility = .hidden
        w.isReleasedWhenClosed = false
        w.setContentSize(w.contentViewController!.view.fittingSize)
        w.center()
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        setup = w
    }

    // F1 anywhere (fn+F1 if yours is the brightness key)
    private func f1() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, me in
            let d = Unmanaged<AppDelegate>.fromOpaque(me!).takeUnretainedValue()
            d.film.on.toggle()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), nil)
        var ref: EventHotKeyRef?
        RegisterEventHotKey(UInt32(kVK_F1), 0, EventHotKeyID(signature: 0x54_52_4B_42, id: 1), GetApplicationEventTarget(), 0, &ref)
    }
}
