import AppKit

// what an app's own buttons say is on. "Unmute mic" means you're muted. for the ones that say nothing in their menus, like Teams and Outlook.
// only ever looks at buttons, never your messages, and never presses anything. only works in english, anywhere else it just stays off. only for Do.q
enum Buttons {
    struct Seen { let e: AXUIElement, label: String, on: Bool, tab: Bool }
    private static let eyes = DispatchQueue(label: "buttons", qos: .utility)   // a whole window takes a while, so nobody waits for it
    private static var app = "", all: [Seen] = [], known: [String: AXUIElement] = [:], next = 0.0, looking = false

    // on = what the button says while it's on, off = while it's not
    static func says(_ app: String, on: [String], off: [String]) -> Bool {
        find(app, on[0], tab: false) { state($0.label, on: on, off: off) != nil }.flatMap { state($0.label, on: on, off: off) } ?? false
    }
    // the one that's open
    static func open(_ app: String, _ tab: String) -> Bool { find(app, tab, tab: true) { starts($0.label, tab) }?.on ?? false }

    static func state(_ label: String, on: [String], off: [String]) -> Bool? {
        if on.contains(where: { starts(label, $0) }) { return true }
        return off.contains(where: { starts(label, $0) }) ? false : nil
    }
    // whole words. there's often a shortcut or a number after it
    static func starts(_ label: String, _ s: String) -> Bool {
        let l = label.lowercased(), s = s.lowercased()
        return l.hasPrefix(s) && l.dropFirst(s.count).first?.isLetter != true
    }

    private static func find(_ id: String, _ key: String, tab: Bool, _ fits: (Seen) -> Bool) -> Seen? {
        if app != id { app = id; all = []; known = [:]; next = 0 }
        // the same button usually just changes what it says, so ask that one first
        if let e = known[key], let s = read(e), s.tab == tab, fits(s) { return s }
        known[key] = nil
        for old in all where old.tab == tab && fits(old) {
            if let s = read(old.e), s.tab == tab, fits(s) { known[key] = s.e; return s }
        }
        look()
        return nil
    }
    private static func look() {
        guard !looking, now() > next, AXIsProcessTrusted(), let p = NSRunningApplication.runningApplications(withBundleIdentifier: app).first?.processIdentifier else { return }
        looking = true
        let id = app
        eyes.async {
            let found = scan(p)
            Do.q.async { looking = false; if id == app { all = found; next = now() + 4 } }
        }
    }

    private static let kinds: Set<String> = [kAXButtonRole, kAXCheckBoxRole, kAXMenuButtonRole, kAXPopUpButtonRole]
    private static let skip: Set<String> = [kAXOutlineRole, kAXTableRole, kAXTextAreaRole, kAXTextFieldRole, kAXStaticTextRole, kAXImageRole, kAXMenuBarRole]   // your mail and your messages
    static func scan(_ p: pid_t) -> [Seen] {
        var found: [Seen] = [], w: CFTypeRef?
        let until = now() + 3
        func walk(_ e: AXUIElement, _ deep: Int) {
            guard deep < 45, now() < until, let role = ask(e, [kAXRoleAttribute])?[0] as? String, !skip.contains(role) else { return }
            if kinds.contains(role) { if let s = read(e) { found.append(s) }; return }
            for k in ask(e, [kAXChildrenAttribute])?[0] as? [AXUIElement] ?? [] { walk(k, deep + 1) }
        }
        AXUIElementCopyAttributeValue(AXUIElementCreateApplication(p), kAXWindowsAttribute as CFString, &w)
        for e in w as? [AXUIElement] ?? [] { walk(e, 0) }
        return found
    }
    private static func read(_ e: AXUIElement) -> Seen? {
        AXUIElementSetMessagingTimeout(e, 0.3)
        guard let a = ask(e, [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXRoleAttribute]) else { return nil }
        let label = [a[0], a[1]].compactMap { $0 as? String }.first { !$0.isEmpty } ?? ""
        return label.isEmpty || label.count > 60 ? nil : Seen(e: e, label: label, on: a[2] as? Int == 1, tab: a[3] as? String == kAXCheckBoxRole)
    }
    private static func ask(_ e: AXUIElement, _ names: [String]) -> [Any]? {
        var v: CFArray?
        return AXUIElementCopyMultipleAttributeValues(e, names as CFArray, [], &v) == .success ? v as? [Any] : nil
    }
}
