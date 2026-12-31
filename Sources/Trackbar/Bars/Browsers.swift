import AppKit

extension AppBar {
    static let chrome = browser("Chrome", "com.google.Chrome", icons: "Google/Chrome")
    static let arc = browser("Arc", "company.thebrowser.Browser", icons: "Arc/User Data", now: "0", go: "tell tab %d of front window to select")
    // macOS keeps safari's icons to itself, so those get a letter
    static let safari = browser("Safari", "com.apple.Safari", now: "index of current tab of front window", titles: "name of tabs of front window",
                                go: "set current tab of front window to tab %d of front window")
    static let dia = browser("Dia", "company.thebrowser.dia", icons: "Dia/User Data", now: "isFocused of tabs of front window", ids: "id of tabs of front window", go: "focus tab %d of front window",
                             goID: "focus (first tab of front window whose id is \"%@\")", extra: [.button("Chat", "bubble.left", width: 48) { Do.key("e", .maskCommand) }])

    // now = the open tab's number, or a list of true/false
    private static func browser(_ name: String, _ app: String, icons: String? = nil, now: String = "active tab index of front window", titles: String = "title of tabs of front window",
                                ids: String = "{}", go: String = "set active tab index of front window to %d", goID: String? = nil, extra: [Control] = []) -> AppBar {
        let tabs = """
        tell application id "\(app)"
            if (count of windows) is 0 then return {0, {}, {}, {}}
            return {\(now), \(titles), URL of tabs of front window, \(ids)}
        end tell
        """
        return AppBar(name: name, apps: [app], controls: [
            .button("Back", NSImage.touchBarGoBackTemplateName, width: 40) { Do.key("[", .maskCommand) },
            .button("Forward", NSImage.touchBarGoForwardTemplateName, width: 40) { Do.key("]", .maskCommand) }.join,
            .button("Search", NSImage.touchBarSearchTemplateName, width: 48) { Do.key("l", .maskCommand) },
            .picker("Tabs", get: {
                guard Do.running(app) else { return Reading(title: "No tabs open") }   // or asking opens it again
                let (r, denied) = Do.script(app, tabs, keep: true)
                guard let r, let list = r.atIndex(2), list.numberOfItems > 0 else { return Reading(title: denied ? Do.needsOK : "No tabs open") }
                func all(_ i: Int) -> [String] { (1...list.numberOfItems).map { r.atIndex(i)?.atIndex($0)?.stringValue ?? "" } }
                let items = all(2)
                var at = Int(r.atIndex(1)?.int32Value ?? 1)
                if let flags = r.atIndex(1), flags.numberOfItems > 0 { at = (1...flags.numberOfItems).first { flags.atIndex($0)?.booleanValue == true } ?? 1 }
                let urls = all(3)
                return Reading(items: items, sites: urls.map(site), icons: icons.map { SiteIcon.find(urls, in: $0) } ?? [], ids: all(4), index: min(max(at - 1, 0), items.count - 1))
            }, pick: { r in
                guard Do.running(app) else { return }
                // by id if we can, since a tab might've opened or closed while you were sliding
                let id = r.ids.indices.contains(r.index) ? r.ids[r.index] : ""
                let plain = !id.isEmpty && id.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }
                let how = goID.flatMap { plain ? String(format: $0, id) : nil } ?? String(format: go, r.index + 1)
                _ = Do.script(app, "tell application id \"\(app)\" to " + how)
            }).with { $0.firm = true; $0.peek = nil },   // you slide past these all day, so brushing one shouldn't switch you
            .button("New Tab", NSImage.touchBarAddTemplateName, width: 48) { Do.key("t", .maskCommand) },
        ] + extra)
    }

    // just the name of the site, for a letter and a color when there's no icon
    static func site(_ url: String) -> String {
        let h = URLComponents(string: url)?.host ?? ""
        return h.hasPrefix("www.") ? String(h.dropFirst(4)) : h
    }
}
