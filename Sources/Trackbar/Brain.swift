import AppKit
import FoundationModels

// for apps we've got no rules for: apple's own model, the one that runs on your Mac, looks at what the app's menus can do and picks.
// it thinks ahead while you're not looking, so nobody waits for it
enum Brain {
    struct Item { let title: String, e: AXUIElement }
    private static let q = DispatchQueue(label: "brain", qos: .utility)
    private static var thoughts: [String: (move: Move?, at: Double)] = [:]   // Do.q only
    private static var thinking = false

    // what we've already come up with. nil the first time, and then it's there a second later
    static func guess(_ id: String, _ me: NSRunningApplication) -> Move? {
        let key = id + "|" + (Habits.last(in: id, within: 120) ?? "")
        let had = thoughts[key]
        if !thinking, had.map({ now() - $0.at > 45 }) ?? true, SystemLanguageModel.default.isAvailable, Locale.preferredLanguages.first?.hasPrefix("en") == true {
            thinking = true
            let pid = me.processIdentifier, name = Next.name(id) ?? id
            q.async {
                let items = menu(pid), title = window(pid)
                Task.detached {
                    let i = await ask(name, title, items.map(\.title))
                    Do.q.async {
                        thinking = false
                        if thoughts.count > 40 { thoughts = [:] }
                        let it = i.map { items[$0] }
                        thoughts[key] = (it.map { it in
                            Move(id: "menu " + it.title, word: it.title, icon: "", says: it.title, app: id, score: 45) { AXUIElementPerformAction(it.e, kAXPressAction as CFString) }
                        }, now())
                    }
                }
            }
        }
        return had?.move
    }

    static func ask(_ app: String, _ window: String, _ items: [String]) async -> Int? {
        guard items.count > 1 else { return nil }
        let s = LanguageModelSession(instructions: "Someone is in the middle of working in the window shown, in a Mac app. Choose the one menu command they'd most likely use next on what's already open: running it, playing it, marking it up, finding something in it. They already have a window and a document, so opening or making a new one is rarely right. Answer with only its number.")
        let said = try? await s.respond(to: "App: \(app)\nWindow: \(window)\nCommands:\n" + items.enumerated().map { "\($0 + 1). \($1)" }.joined(separator: "\n"), options: GenerationOptions(temperature: 0, maximumResponseTokens: 8))
        return said.flatMap { number($0.content, items.count) }
    }
    static func number(_ s: String, _ n: Int) -> Int? {
        guard let i = Int(s.drop { !$0.isNumber }.prefix { $0.isNumber }), (1...n).contains(i) else { return nil }
        return i - 1
    }

    // anything you'd be sorry about, and anything that's just housekeeping
    private static let never: Set<String> = ["quit", "close", "delete", "remove", "erase", "empty", "log", "sign", "shut", "restart", "force", "send", "post", "publish", "submit", "pay", "buy", "order", "reset", "clear",
                                             "discard", "revert", "uninstall", "hide", "minimize", "minimise", "zoom", "services", "about", "settings", "preferences", "trash", "bin", "eject", "block", "leave", "end", "archive", "move",
                                             "print", "undo", "redo", "repeat", "cut", "copy", "paste", "select", "screen", "full", "share", "export", "replace", "merge", "push", "commit", "deploy", "kill", "stop", "terminate", "cancel", "accept", "decline",
                                             "unsubscribe", "disconnect", "forget", "overwrite", "exit", "page", "dictation", "emoji", "writing", "speech", "window", "autofill", "all"]
    static func safe(_ title: String) -> Bool {
        let w = title.lowercased().split { !$0.isLetter }.map(String.init)
        return !w.isEmpty && title.count < 26 && !w.contains { never.contains($0) }
    }

    // the ones with a shortcut are the ones that matter
    static func menu(_ pid: pid_t) -> [Item] {
        guard let bar = get(AXUIElementCreateApplication(pid), kAXMenuBarAttribute) else { return [] }
        var out: [Item] = [], seen: Set<String> = []
        let until = now() + 2
        for top in kids(bar as! AXUIElement).dropFirst(2) {
            if ["Window", "Help"].contains(get(top, kAXTitleAttribute) as? String ?? "") { continue }
            for menu in kids(top) { for i in kids(menu) where out.count < 36 && now() < until {
                guard let c = get(i, kAXMenuItemCmdCharAttribute) as? String, !c.isEmpty, get(i, kAXEnabledAttribute) as? Bool == true,
                      let t = (get(i, kAXTitleAttribute) as? String)?.replacingOccurrences(of: "…", with: "").trimmingCharacters(in: CharacterSet(charactersIn: "\u{200E}\u{200F} ")), safe(t), seen.insert(t).inserted else { continue }
                out.append(Item(title: t, e: i))
            } }
        }
        return out
    }
    private static func window(_ pid: pid_t) -> String {
        guard let w = get(AXUIElementCreateApplication(pid), kAXFocusedWindowAttribute) else { return "" }
        return String((get(w as! AXUIElement, kAXTitleAttribute) as? String ?? "").prefix(80))
    }
    private static func get(_ e: AXUIElement, _ a: String) -> CFTypeRef? { var v: CFTypeRef?; return AXUIElementCopyAttributeValue(e, a as CFString, &v) == .success ? v : nil }
    private static func kids(_ e: AXUIElement) -> [AXUIElement] { get(e, kAXChildrenAttribute) as? [AXUIElement] ?? [] }
}
