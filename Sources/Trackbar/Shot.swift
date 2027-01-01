import SwiftUI

// Trackbar --shot out.png [dia|finder|music|control strip|volume|any other bar's name|hello|apps|look|allow|try|yours|move|error|settings [at Dia|Permissions|About]|film] [dark]
// poses the real views in a real window, since glass only renders on screen
enum Shot {
    @MainActor static func run(_ path: String, _ name: String) -> Never {
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        let dark = CommandLine.arguments.contains("dark"), m = Model()
        // flip = light bar over a dark page, or the other way round
        app.appearance = NSAppearance(named: dark != CommandLine.arguments.contains("flip") ? .darkAqua : .aqua)
        m.visible = true
        flat = CommandLine.arguments.contains("flat")
        let glass = CommandLine.arguments.contains("glass")
        let of = CommandLine.arguments.firstIndex(of: "at").map { CommandLine.arguments[$0 + 1] } ?? name
        var bar = name == "more" ? .more : AppBar.all.first { $0.name.lowercased() == of.lowercased() } ?? .everywhere
        if CommandLine.arguments.contains("call") { bar = bar.calling(Layout()) }   // what it turns into on a call
        if ["settings", "try", "yours"].contains(name) { Settings.shared.ready = true }
        let some: [String: Permissions.State] = ["com.apple.finder": .on, "company.thebrowser.dia": .on, "com.microsoft.Word": .ask, "com.microsoft.Powerpoint": .off]
        Permissions.shared.pose(CommandLine.arguments.contains("allowed") ? Dictionary(uniqueKeysWithValues: Permissions.shared.apps.map { ($0.apps[0], .on) }) : some, access: CommandLine.arguments.contains("allowed"))
        func at(_ c: String) -> Int? { bar.controls.firstIndex { $0.name == c } }
        var r = Shot.sample
        if name == "everywhere" { r["Play or Pause"] = CommandLine.arguments.contains("song") ? song(0.38) : Reading() }
        let sites = r["Tabs"]!.sites.map { "https://\($0)/" }, has = CommandLine.arguments.contains
        // vol 0.3, bright 0.1, silent = the strip at that level. lit = every key that can be on, is
        func level(_ c: String) -> Double? { CommandLine.arguments.firstIndex(of: c).flatMap { Double(CommandLine.arguments[$0 + 1]) } }
        if let v = level("vol") { r["Volume"] = Reading(value: v); r["Mute"] = Reading(on: v == 0) }
        if let b = level("bright") { r["Brightness"] = Reading(value: b) }
        if has("silent") { r["Volume"]?.hushed = true; r["Mute"] = Reading(on: true) }
        for k in ["Louder", "Quieter"] { r[k] = r["Volume"] }; for k in ["Brighter", "Dimmer"] { r[k] = r["Brightness"] }
        if has("lit") { for c in bar.controls where c.lights || c.read != nil && c.kind == .button && !c.level && !c.mode { r[c.name] = Reading(on: true) } }
        // next Save, join, home = the smart key with something on it
        if let i = CommandLine.arguments.firstIndex(of: "next") {
            let id = bar.apps.first ?? "", to = has("home") ? "com.microsoft.teams2" : ""
            r[AppBar.nextKey] = has("join") ? Reading(title: "Join", by: "Join Design Review, in 2 min", ids: ["j"], fill: Tint.of("com.microsoft.teams2"), icon: "video.fill")
                : Reading(title: has("home") ? "Teams" : CommandLine.arguments[i + 1], by: has("home") ? "Back to your call in Teams" : "Save your changes", ids: ["s"], fill: Tint.of(has("home") ? to : id), icon: "square.and.arrow.down", home: to)
        }
        if let i = CommandLine.arguments.firstIndex(of: "back") { r["Rewind"] = Reading(title: CommandLine.arguments[i + 1]) }
        if has("icons") { r["Tabs"]?.icons = SiteIcon.find(sites, in: "Dia/User Data") }
        if has("many"), let t = r["Tabs"] { r["Tabs"] = Reading(items: t.items + t.items, sites: t.sites + t.sites, icons: t.icons + t.icons, index: 2) }   // for people with a lot of tabs
        if has("presenting") { for c in bar.controls where c.onName != nil { r[c.name] = Reading(on: true) } }
        if has("gear") { bar = bar.geared(true) }
        if has("calling") || has("muted") { bar = bar.calling(true); r[AppBar.mic.id] = Reading(on: has("muted")) }
        // unfold = that key, opened up
        if let i = CommandLine.arguments.firstIndex(of: "unfold"), let k = at(CommandLine.arguments[i + 1]), let b = bar.unfolding(bar.controls[k]) { bar = b }
        // recent = what you've got open, on the key in the corner. resting = your finger's only on it
        if has("recent") { r[AppBar.lastApp] = Recent.read() }
        // on = which key the finger's on. volume = the strip's slider, open
        let on = CommandLine.arguments.firstIndex(of: "on").flatMap { i in CommandLine.arguments.count > i + 1 ? at(CommandLine.arguments[i + 1]) : nil }
        let slid = CommandLine.arguments.contains("slid") ? at("Volume") : nil
        m.pose(bar, r, x: 0.5, hover: slid ?? on, grabbed: slid ?? on.flatMap { bar.controls[$0].drags && !has("resting") ? $0 : nil })
        let hi = Welcome(m), page = ["hello": Welcome.Step.hello, "apps": .apps, "look": .look, "allow": .access, "try": .play, "yours": .yours][name]
        if let page { hi.go(page) }
        // a fake finger goes through the real checklist. done = it lifts too
        if page == .play {
            m.visible = false; m.touching = false; m.hover = nil; m.grabbed = nil
            for i in 0...20 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2 + Double(i) * 0.02) { m.handle(i == 0 ? .down(0.1) : .move(0.1 + Double(i) * 0.03), now()) }
            }
            if CommandLine.arguments.contains("done") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { m.handle(.up, now()) } }
        }
        let size = page == nil ? CGSize(width: 1240, height: 300) : WelcomeView.size
        let view = ZStack {
            LinearGradient(colors: dark ? [Color(red: 0.08, green: 0.1, blue: 0.25), Color(red: 0.4, green: 0.16, blue: 0.4), Color(red: 0.75, green: 0.35, blue: 0.3)]
                                        : [Color(red: 0.55, green: 0.76, blue: 0.95), Color(red: 0.93, green: 0.8, blue: 0.85), Color(red: 0.98, green: 0.7, blue: 0.5)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            // stuff to look through, or you can't tell what the glass is doing
            if CommandLine.arguments.contains("busy") {
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(0..<18, id: \.self) { _ in Text(String(repeating: "the quick brown fox jumps over the lazy dog ", count: 4)).font(.system(size: 14)).lineLimit(1) }
                }
                .foregroundStyle(dark ? .white : .black).background(dark ? .black : .white)
            } else if !CommandLine.arguments.contains("plain") {
                Circle().fill(.white.opacity(dark ? 0.15 : 0.5)).frame(width: 190).offset(x: -210, y: 95)
                Circle().fill(.orange.opacity(0.65)).frame(width: 150).offset(x: 40, y: 150)
                Circle().fill(.blue.opacity(0.45)).frame(width: 210).offset(x: 250, y: 80)
            }
            switch name {
            case _ where page != nil: WelcomeView(w: hi)
            case "move": SetupView(need: .move).background(.background, in: .rect(cornerRadius: 20))
            case "error": SetupView(need: .trackpad).background(.background, in: .rect(cornerRadius: 20))
            case "film": VStack { PadView(m: m); BarView(m: m, look: glass).padding(.bottom, 30) }
            default: BarView(m: m, look: glass).padding(.bottom, 60)
            }
        }
        .frame(width: size.width, height: size.height)

        // flat = no glass, but it works with the screen asleep
        if flat {
            let r = ImageRenderer(content: view.environment(\.colorScheme, dark ? .dark : .light))
            r.scale = 2
            guard let i = r.cgImage, let png = NSBitmapImageRep(cgImage: i).representation(using: .png, properties: [:]) else { exit(1) }
            exit((try? png.write(to: URL(fileURLWithPath: path))) == nil ? 1 : 0)
        }

        if name == "settings" {
            let w = SettingsWindow(film: Film(m), live: m, help: {}).make(at: AppBar.all.first { $0.name == of }?.id ?? ([SettingsWindow.permissions, SettingsWindow.about].contains(of) ? of : SettingsWindow.general))
            if CommandLine.arguments.contains("call") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { Settings.shared.onCall = true } }
            w.orderFrontRegardless()
            // drag x y x y, to see a key move. only our own window hears about it
            let a = CommandLine.arguments
            if let i = a.firstIndex(of: "drag"), a.count > i + 4 {
                let p = a[(i + 1)...(i + 4)].compactMap(Double.init), n = 14, held = a.contains("hold")
                for s in 0...n + 1 where !(held && s == n + 1) {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.8 + Double(s) * 0.03) {
                        let k = min(Double(s) / Double(n), 1), at = CGPoint(x: p[0] + (p[2] - p[0]) * k, y: w.frame.height - p[1] - (p[3] - p[1]) * k)
                        NSEvent.mouseEvent(with: s == 0 ? .leftMouseDown : s > n ? .leftMouseUp : .leftMouseDragged, location: at, modifierFlags: [], timestamp: now(), windowNumber: w.windowNumber,
                                           context: nil, eventNumber: 0, clickCount: 1, pressure: 1).map(w.sendEvent)
                    }
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { exit(save(NSApp.windows.first { $0.isVisible && $0.className.contains("Popover") } ?? w, path) ? 0 : 1) }
            app.run()
        }
        let w = Panel(view, size: size)   // same kind of window as the real thing
        w.level = .floating
        w.center()
        w.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + (page == .hello ? 4.4 : page == .play ? 1.6 : 0.8) + (CommandLine.arguments.firstIndex(of: "after").flatMap { Double(CommandLine.arguments[$0 + 1]) } ?? 0)) { exit(save(w, path) ? 0 : 1) }
        app.run()
        exit(1)
    }

    // something to draw before we've heard from the real thing
    static let sample = ["Brightness": Reading(value: 0.8), "Volume": Reading(value: 0.62), "Play or Pause": Reading(on: true), "Song": song(0.38), "List": Reading(on: true),
                         "Heading 1": Reading(on: true), "Bold": Reading(on: true),
                         "Slides": Reading(items: (1...14).map { $0 == 3 ? "Where the time goes" : "Slide \($0)" }, sites: (1...14).map { "#\($0)" }, index: 2),
                         "Sheets": Reading(items: ["Budget", "Forecast", "2026", "Raw Data", "Notes"], sites: ["Budget", "Forecast", "2026", "Raw Data", "Notes"], index: 1),
                         "Tabs": Reading(items: ["Inbox", "trackbar", "Human Interface Guidelines | Apple Developer", "Weekend plans", "Figma", "Docs", "YouTube", "Home", "Claude", "Recipes", "Jobs", "Deployments"],
                                         sites: ["mail.google.com", "github.com", "developer.apple.com", "www.notion.so", "www.figma.com", "docs.google.com", "www.youtube.com", "x.com", "claude.ai", "food.example.com",
                                                 "www.linkedin.com", "vercel.com"], index: 2)]

    // made up song with a made up cover, so nobody's real album ends up in the pictures
    static func song(_ at: Double, playing: Bool = true) -> Reading {
        let art = NSImage(size: NSSize(width: 256, height: 256), flipped: false) { r in
            NSGradient(colors: [NSColor(red: 0.1, green: 0.13, blue: 0.42, alpha: 1), NSColor(red: 0.93, green: 0.33, blue: 0.42, alpha: 1), NSColor(red: 1, green: 0.72, blue: 0.4, alpha: 1)])!.draw(in: r, angle: 90)
            NSColor(red: 1, green: 0.93, blue: 0.75, alpha: 1).setFill()
            NSBezierPath(ovalIn: NSRect(x: 68, y: 74, width: 120, height: 120)).fill()
            NSColor(red: 0.1, green: 0.13, blue: 0.42, alpha: 1).setFill()
            for (i, h) in [30.0, 14, 9, 5].enumerated() { NSRect(x: 0, y: [0.0, 44, 74, 98][i], width: 256, height: h).fill() }
            return true
        }
        return Reading(value: at, on: playing, title: "Low Tide", by: "Sunday Static", cover: Cover("sample", art), seconds: 243)
    }

    // our own window, so this doesn't need screen recording
    private static func save(_ w: NSWindow, _ path: String) -> Bool {
        typealias Grab = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let p = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage"),
              let img = unsafeBitCast(p, to: Grab.self)(.null, 1 << 3, UInt32(w.windowNumber), 1 | 8)?.takeRetainedValue(),
              let png = NSBitmapImageRep(cgImage: img).representation(using: .png, properties: [:]) else { print("couldn't grab the window"); return false }
        do { try png.write(to: URL(fileURLWithPath: path)); return true } catch { print("couldn't save: \(error)"); return false }
    }
}
