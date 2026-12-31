import AppKit

// what an app's own menus say is on. a tick, or "Hide Sidebar" when it's showing. we find the item by its shortcut, and never press anything.
// for the apps that can't be asked with a script. only for Do.q
enum Ticks {
    private struct Key: Hashable { let char: String, mods: Int }
    private static var app = "", items: [Key: AXUIElement] = [:], until = 0.0

    static func on(_ app: String, _ c: String, _ f: CGEventFlags = .maskCommand) -> Bool {
        item(app, c, f).map { !(get($0, kAXMenuItemMarkCharAttribute) as? String ?? "").isEmpty } ?? false
    }
    // some apps change the words instead. only works in english, anywhere else it just stays off
    static func says(_ words: String, _ app: String, _ c: String, _ f: CGEventFlags = .maskCommand) -> Bool {
        (item(app, c, f).flatMap { get($0, kAXTitleAttribute) as? String })?.contains(words) ?? false
    }

    // the way menus write it down. no ⌘ is a thing they mention, ⌘ isn't
    static func mods(_ f: CGEventFlags) -> Int {
        (f.contains(.maskShift) ? 1 : 0) | (f.contains(.maskAlternate) ? 2 : 0) | (f.contains(.maskControl) ? 4 : 0) | (f.contains(.maskCommand) ? 0 : 8)
    }
    private static func item(_ id: String, _ c: String, _ f: CGEventFlags) -> AXUIElement? {
        if app != id || now() > until { learn(id) }
        return items[Key(char: c.uppercased(), mods: mods(f))]
    }
    // goes through the menus once for all the keys on the bar. some apps rebuild theirs, so not for long
    private static func learn(_ id: String) {
        app = id; items = [:]
        defer { until = now() + 3 }
        guard AXIsProcessTrusted(), let p = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.processIdentifier,
              let bar = get(AXUIElementCreateApplication(p), kAXMenuBarAttribute) else { return }
        func walk(_ e: AXUIElement, _ deep: Int) {
            for menu in kids(e) { for i in kids(menu) {
                if let c = get(i, kAXMenuItemCmdCharAttribute) as? String, !c.isEmpty {
                    let k = Key(char: c.uppercased(), mods: get(i, kAXMenuItemCmdModifiersAttribute) as? Int ?? 0)
                    if items[k] == nil { items[k] = i }
                }
                if deep < 1 { walk(i, deep + 1) }
            } }
        }
        for top in kids(bar as! AXUIElement).dropFirst(2) { walk(top, 0) }   // not apple's, or the app's own
    }
    private static func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
    private static func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
}

extension Control {
    // lights up while that's true, and swaps in the second icon if there is one
    func lit(_ icon: String? = nil, _ on: @escaping () -> Bool) -> Control { with { $0.onIcon = icon; $0.lights = true; $0.read = { Reading(on: on()) } } }
}
