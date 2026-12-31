import AppKit

// what an app's own buttons say is on. "Unmute mic" means you're muted. for the ones that say nothing in their menus, like Teams and Outlook.
// only ever looks at buttons, never your messages, and never presses anything. only works in english, anywhere else it just stays off. only for Do.q
enum Buttons {
    struct Seen { let e: AXUIElement, names: [String], on: Bool, tab: Bool }   // teams calls it Mic and then says unmute somewhere else, so all of them
    private static let eyes = DispatchQueue(label: "buttons", qos: .utility)   // a whole window takes a while, so nobody waits for it
    // one of these for every app, since the smart key asks about ones you're not in
    private struct Look { var all: [Seen] = [], known: [String: AXUIElement] = [:], next = 0.0, looking = false }
    private static var looks: [String: Look] = [:]

    // on = what the button says while it's on, off = while it's not
    static func says(_ app: String, on: [String], off: [String]) -> Bool {
        find(app, on[0], tab: false) { state($0.names, on: on, off: off) != nil }.flatMap { state($0.names, on: on, off: off) } ?? false
    }
    // is there one at all?
    static func has(_ app: String, _ any: [String]) -> Bool { find(app, any[0] + "?", tab: false) { s in any.contains { w in s.names.contains { starts($0, w) } } } != nil }
    // the one that's open
    static func open(_ app: String, _ tab: String) -> Bool { find(app, tab, tab: true) { s in s.names.contains { starts($0, tab) } }?.on ?? false }

    static func state(_ names: [String], on: [String], off: [String]) -> Bool? {
        let all = names.compactMap { state($0, on: on, off: off) }
        return all.contains(true) ? true : all.first
    }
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
        var l = looks[id] ?? Look()
        defer { looks[id] = l }
        // the same button usually just changes what it says, so ask that one first
        if let e = l.known[key], let s = read(e), s.tab == tab, fits(s) { return s }
        l.known[key] = nil
        for old in l.all where old.tab == tab && fits(old) {
            if let s = read(old.e), s.tab == tab, fits(s) { l.known[key] = s.e; return s }
        }
        look(id, &l)
        return nil
    }
    private static func look(_ id: String, _ l: inout Look) {
        guard !l.looking, now() > l.next, AXIsProcessTrusted(), let p = NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.processIdentifier else { return }
        l.looking = true
        eyes.async {
            let found = scan(p)
            Do.q.async { looks[id]?.looking = false; looks[id]?.all = found; looks[id]?.next = now() + 4 }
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
        guard let a = ask(e, [kAXTitleAttribute, kAXDescriptionAttribute, kAXValueAttribute, kAXRoleAttribute, kAXHelpAttribute]) else { return nil }
        let names = [a[0], a[1], a[4]].compactMap { $0 as? String }.filter { !$0.isEmpty && $0.count <= 60 }
        return names.isEmpty ? nil : Seen(e: e, names: names, on: a[2] as? Int == 1, tab: a[3] as? String == kAXCheckBoxRole)
    }
    private static func ask(_ e: AXUIElement, _ names: [String]) -> [Any]? {
        var v: CFArray?
        return AXUIElementCopyMultipleAttributeValues(e, names as CFArray, [], &v) == .success ? v as? [Any] : nil
    }
}
