import AppKit

// slide back through everything you've done, and forward again. it's the app's own undo and redo, so it works wherever those do. only for Do.q
enum Rewind {
    private static var app: pid_t = 0, undo: AXUIElement?, redo: AXUIElement?, redoKey: (Character, CGEventFlags) = ("z", [.maskCommand, .maskShift])
    private static var back = 0

    // what its menu says. nil if it hasn't got one
    struct Item: Equatable { var title: String, on: Bool }
    // can we go that way? an app that never says what it'd redo might just always say yes, so then it's only what we took back ourselves
    static func can(_ d: Int, undo: Item?, redo: Item?, back: Int) -> Bool {
        if d < 0 { return undo?.on ?? false }
        guard let redo, redo.on, !redo.title.hasPrefix("Repeat") else { return false }   // word's ⌘Y does the last thing over again when there's nothing to redo
        return back > 0 || redo.title.count > 5 && redo.title.contains(" ")
    }
    static func says(undo: Item?, back: Int) -> String {
        back > 0 ? "\(back) step\(back == 1 ? "" : "s") back" : undo?.on == true ? undo!.title : "Nothing to Undo"
    }

    // false = that's as far as it goes
    static func step(_ d: Int) -> Bool {
        find()
        guard can(d, undo: look(undo), redo: look(redo), back: back) else { if d > 0 { back = 0 }; return false }
        if d < 0 { Do.key("z", .maskCommand); back += 1 } else { Do.key(redoKey.0, redoKey.1); back = max(back - 1, 0) }
        Thread.sleep(forTimeInterval: 0.03)   // or the menu's still talking about the last one
        return true
    }
    static func read() -> Reading {
        find()
        if back > 0, let r = look(redo), !r.on { back = 0 }   // you've done something new since
        return Reading(title: says(undo: look(undo), back: back))
    }

    private static func look(_ e: AXUIElement?) -> Item? {
        guard let e, let t = get(e, kAXTitleAttribute) as? String else { return nil }
        return Item(title: t.split(whereSeparator: \.isWhitespace).joined(separator: " "), on: get(e, kAXEnabledAttribute) as? Bool ?? false)
    }
    private static func find() {
        guard let p = NSWorkspace.shared.frontmostApplication?.processIdentifier, p != getpid() else { app = 0; undo = nil; redo = nil; back = 0; return }
        if p == app, undo.map({ get($0, kAXTitleAttribute) != nil }) ?? false { return }
        if p != app { back = 0 }
        app = p; undo = nil; redo = nil
        guard let bar = get(AXUIElementCreateApplication(p), kAXMenuBarAttribute) else { return }
        for top in kids(bar as! AXUIElement).dropFirst(2) { for menu in kids(top) {
            for i in kids(menu) {
                guard let c = get(i, kAXMenuItemCmdCharAttribute) as? String, ["Z", "Y"].contains(c) else { continue }
                let m = get(i, kAXMenuItemCmdModifiersAttribute) as? Int
                if c == "Z", m == 0, undo == nil { undo = i }
                if c == "Z", m == 1 { redo = i; redoKey = ("z", [.maskCommand, .maskShift]) }
                if c == "Y", m == 0, undo != nil, redo == nil { redo = i; redoKey = ("y", .maskCommand) }   // always right after undo. finder's ⌘Y is quick look
            }
            if undo != nil { return }
        } }
    }
    private static func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
    private static func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
}
