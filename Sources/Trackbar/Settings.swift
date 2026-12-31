import SwiftUI

@Observable final class Settings {
    static let shared = Settings()
    @ObservationIgnored private let d = UserDefaults.standard

    var strip: Double { didSet { d.set(strip, forKey: "strip"); apply() } }         // share of the pad
    var bottom: Bool { didSet { d.set(bottom, forKey: "bottom"); apply() } }          // which edge
    var strength: Double { didSet { d.set(strength, forKey: "strength"); apply() } }
    var push: Double { didSet { d.set(push, forKey: "push") } }                      // how hard you press to get volume and brightness. 0 = just rest
    var stay: Double { didSet { d.set(stay, forKey: "stay") } }                      // seconds it's up after you let go
    var glass: Bool { didSet { d.set(glass, forKey: "glass") } }
    var gear: Bool { didSet { d.set(gear, forKey: "gear"); arrange() } }            // settings on the end of the bar
    var off: Set<String> { didSet { d.set(Array(off), forKey: "off"); changed() } }
    var layouts: [String: Layout] { didSet { save(layouts, "layouts"); arrange() } }   // by bar
    var added: [OwnApp] { didSet { save(added, "added"); arrange() } }
    var welcomed: Bool { didSet { d.set(welcomed, forKey: "welcomed") } }
    var ready = false          // Accessibility is on and the strip is live
    private(set) var bars: [AppBar] = AppBar.all   // with your changes. the default one's first
    var page = SettingsWindow.general   // the one the window's on
    @ObservationIgnored private var edits = 0
    @ObservationIgnored var trying: String? { didSet { if trying != oldValue { changed() } } }   // the bar you're changing, so you can feel it out while you do
    @ObservationIgnored var changed: () -> Void = {}
    @ObservationIgnored var open: () -> Void = {}

    private init() {
        d.register(defaults: ["strip": 0.18, "strength": 0.7, "push": 75.0, "stay": 1.0])
        strip = d.double(forKey: "strip")
        strength = d.double(forKey: "strength")
        push = d.double(forKey: "push")
        stay = min(max(d.double(forKey: "stay"), Settings.stays.lowerBound), Settings.stays.upperBound)
        glass = d.bool(forKey: "glass")
        gear = d.bool(forKey: "gear")
        bottom = d.bool(forKey: "bottom")
        welcomed = d.bool(forKey: "welcomed")
        off = Set(d.stringArray(forKey: "off") ?? [])
        layouts = d.data(forKey: "layouts").flatMap { try? JSONDecoder().decode([String: Layout].self, from: $0) } ?? [:]
        added = d.data(forKey: "added").flatMap { try? JSONDecoder().decode([OwnApp].self, from: $0) } ?? []
        arrange()
    }
    static let stays = 0.5...10.0

    private func save(_ v: some Encodable, _ k: String) { d.set(try? JSONEncoder().encode(v), forKey: k) }

    // the ones it came with, plus yours
    var stock: [AppBar] { AppBar.all + added.map { AppBar(name: $0.name, apps: [$0.id], id: $0.id, controls: Array(AppBar.everywhere.controls[..<AppBar.everywhere.mine])) } }
    private func arrange() {
        edits += 1
        bars = stock.map { $0.arranged(layouts[$0.id] ?? Layout(), edit: edits).geared(gear) }
        changed()
    }

    func apply() {
        Motor.shared.strength = Float(strength)
        let edge = Float(1 - strip)
        Trackpad.shared.lock.with { Trackpad.shared.strip.edge = edge; Trackpad.shared.strip.bottom = bottom }
        changed()
    }
}
