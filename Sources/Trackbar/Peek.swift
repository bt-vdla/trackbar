import AppKit

// a light press shows you what a key would do. ease off and it's like it never happened, press all the way and it stays. only for Do.q
enum Peek {
    enum Back {
        case again      // the same key takes it back
        case undo       // ⌘Z does. but only what we saw happen, or we'd be undoing something of yours
        case undoText   // same, and there's nothing to see unless you've got words selected
        case pick       // tabs and slides go back to the one you were on
        case own        // it knows how itself
    }
    static var looking = false   // someone's only having a look at a tab or a slide
    private static var on: (id: String, ran: Bool, was: Reading, back: Back)?

    static func begin(_ c: Control) {
        guard let back = c.peek else { return }
        on = (c.id, false, c.read?() ?? Reading(), back)
        if back == .undoText, selected == 0 { return }
        c.run()
        on?.ran = true
    }
    // true if it should've stayed but never happened, so it still has to
    static func keep(_ c: Control) {
        let ran = on?.id == c.id && on?.ran == true
        on = nil
        if !ran { c.run() }
    }
    static func end(_ c: Control) {
        guard let o = on, o.id == c.id else { return }
        on = nil
        guard o.ran else { return }
        if o.back == .again { return c.run() }
        // give it a moment to say it's changed
        for _ in 0..<5 {
            if let r = c.read?(), r.on != o.was.on || r.by != o.was.by { return Do.key("z", .maskCommand) }
            Thread.sleep(forTimeInterval: 0.08)
        }
    }

    // how much text you've got selected. 0 if it's not saying. word only tells you if you ask it properly
    static var selected: Int {
        if NSWorkspaceFront.id == AppBar.word.apps[0] { return max(AppBar.text.at(15) ?? 0, 0) }
        var e: CFTypeRef?, r: CFTypeRef?, g = CFRange()
        guard AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute as CFString, &e) == .success, let e,
              AXUIElementCopyAttributeValue(e as! AXUIElement, kAXSelectedTextRangeAttribute as CFString, &r) == .success, let r, AXValueGetValue(r as! AXValue, .cfRange, &g) else { return 0 }
        return g.length
    }
}

extension Control {
    func peeks(_ b: Peek.Back) -> Control { with { $0.peek = b } }
}
