import AppKit

extension AppBar {
    static let chrome = browser("Chrome", "com.google.Chrome")
    static let arc = browser("Arc", "company.thebrowser.Browser", now: "0", go: "tell tab %d of front window to select")
    static let safari = browser("Safari", "com.apple.Safari", now: "index of current tab of front window", titles: "name of tabs of front window",
                                go: "set current tab of front window to tab %d of front window")
    static let dia = browser("Dia", "company.thebrowser.dia", now: "isFocused of tabs of front window", go: "focus tab %d of front window")

    // now = the open tab's number, or a list of true/false
    private static func browser(_ name: String, _ app: String, now: String = "active tab index of front window", titles: String = "title of tabs of front window",
                                go: String = "set active tab index of front window to %d") -> AppBar {
        let tabs = """
        tell application id "\(app)"
            if (count of windows) is 0 then return {0, {}}
            return {\(now), \(titles)}
        end tell
        """
        return AppBar(name: name, apps: [app], controls: [
            .button("Back", "chevron.left") { Do.key(33, .maskCommand) },       // cmd [
            .button("Forward", "chevron.right") { Do.key(30, .maskCommand) },   // cmd ]
            .picker("Tabs", get: {
                let (r, denied) = Do.script(tabs, keep: true)
                guard let r, let list = r.atIndex(2), list.numberOfItems > 0 else { return Reading(title: denied ? Do.needsOK : "No tabs open") }
                let items = (1...list.numberOfItems).map { list.atIndex($0)?.stringValue ?? "" }
                var at = Int(r.atIndex(1)?.int32Value ?? 1)
                if let flags = r.atIndex(1), flags.numberOfItems > 0 { at = (1...flags.numberOfItems).first { flags.atIndex($0)?.booleanValue == true } ?? 1 }
                return Reading(items: items, index: min(max(at - 1, 0), items.count - 1))
            }, pick: { i in _ = Do.script("tell application id \"\(app)\" to " + String(format: go, i + 1)) }),
            .button("New Tab", "plus") { Do.key(17, .maskCommand) },            // cmd T
        ])
    }
}
