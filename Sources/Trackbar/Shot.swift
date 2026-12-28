import SwiftUI

// Trackbar --shot out.png [finder|spotify|chrome|figma|video|hello|allow|try|menu|setup|move|error|settings|film] [dark]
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
        let zoomed = Reading(value: 0.62)
        switch name {
        case "spotify": m.pose(.spotify, ["Song": song(0.38), "Play or Pause": Reading(on: true)], x: 0.4, hover: 0, grabbed: 0)
        case "chrome": m.pose(.chrome, ["Tabs": Reading(items: ["Inbox", "trackbar", "Liquid Glass | Apple Developer", "X", "Figma", "Docs", "YouTube"], index: 2)], x: 0.5, hover: 2, grabbed: 2)
        case "figma": m.pose(.figma, [:], x: 0.52, hover: 2, grabbed: 2)
        case "video": m.pose(.video, [:], x: 0.6, hover: 1, grabbed: 1)
        default: m.pose(.everywhere, ["Brightness": Reading(value: 0.8), "Volume": zoomed, "Play or Pause": CommandLine.arguments.contains("song") ? song(0.38) : Reading()], x: 0.5, hover: 1, grabbed: 1)
        }
        let hi = Welcome(m), page = ["hello": Welcome.Step.hello, "allow": .access, "try": .play, "menu": .menu][name]
        if let page { hi.go(page) }
        // a fake finger goes through the real checklist. done = it lifts too
        if page == .play {
            m.visible = false; m.touching = false; m.hover = nil; m.grabbed = nil
            for i in 0...20 {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.2 + Double(i) * 0.02) { m.handle(i == 0 ? .down(0.1) : .move(0.1 + Double(i) * 0.03), now()) }
            }
            if CommandLine.arguments.contains("done") { DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { m.handle(.up, now()) } }
        }
        if page != nil, !CommandLine.arguments.contains("hidden") { hi.icon = .zero }
        let size = page == nil ? CGSize(width: 900, height: name == "settings" ? 640 : 420) : WelcomeView.size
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
            } else {
                Circle().fill(.white.opacity(dark ? 0.15 : 0.5)).frame(width: 190).offset(x: -210, y: 95)
                Circle().fill(.orange.opacity(0.65)).frame(width: 150).offset(x: 40, y: 150)
                Circle().fill(.blue.opacity(0.45)).frame(width: 210).offset(x: 250, y: 80)
            }
            switch name {
            case _ where page != nil: WelcomeView(w: hi)
            case "setup": SetupView(need: .access).background(.background, in: .rect(cornerRadius: 20))
            case "move": SetupView(need: .move).background(.background, in: .rect(cornerRadius: 20))
            case "error": SetupView(need: .trackpad).background(.background, in: .rect(cornerRadius: 20))
            case "settings": SettingsView(film: Film(m)).glassEffect(.regular, in: .rect(cornerRadius: 16)).scaleEffect(0.95)
            case "film": VStack { PadView(m: m); BarView(m: m).padding(.bottom, 30) }
            default: BarView(m: m).padding(.bottom, 60)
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

        let w = Panel(view, size: size)   // same kind of window as the real thing
        w.level = .floating
        w.center()
        w.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + (page == .hello ? 4.4 : page == .play ? 1.6 : 0.8)) { exit(save(w, path) ? 0 : 1) }
        app.run()
        exit(1)
    }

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
