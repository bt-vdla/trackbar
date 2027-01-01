import AppKit

// the apps you've been in, newest first. it only remembers the order, and only till it quits
enum Recent {
    private static let lock = Lock()
    private(set) static var order: [String] = []
    private static var icons: [String: SiteIcon] = [:]

    static func moved(to id: String) { lock.with { order = bump(id, order.isEmpty ? onScreen() : order) } }
    static func bump(_ id: String, _ o: [String]) -> [String] { [id] + o.filter { $0 != id } }

    // the ones you've been in, then the rest of what's open. never the one you're in
    static func sort(_ open: [String], by order: [String], here: String?) -> [String] {
        let known = order.filter(open.contains)
        return (known + open.filter { !known.contains($0) }).filter { $0 != here }
    }

    static func list() -> [String] {
        let mine = Bundle.main.bundleIdentifier
        var open: [String] = []
        for a in NSWorkspace.shared.runningApplications where a.activationPolicy == .regular { if let id = a.bundleIdentifier, id != mine, !open.contains(id) { open.append(id) } }
        let known = lock.with { if order.isEmpty { order = onScreen() }; return order }
        return sort(open, by: known, here: NSWorkspaceFront.id).filter { Next.name($0) != nil }
    }
    // just started, so we haven't seen you go anywhere. but what's on top is where you've been
    static func onScreen() -> [String] {
        let all = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var out: [String] = []
        for w in all where w[kCGWindowLayer as String] as? Int == 0 {
            if let p = w[kCGWindowOwnerPID as String] as? pid_t, let id = NSRunningApplication(processIdentifier: p)?.bundleIdentifier, !out.contains(id) { out.append(id) }
        }
        return out
    }

    // newest on the right, where your finger is
    static func read() -> Reading {
        let ids = Array(list().reversed())
        return Reading(items: ids.map { Next.name($0) ?? "" }, icons: ids.map(icon), ids: ids, index: max(ids.count - 1, 0))
    }
    static func back() { if let id = list().first { Do.open(id) } }

    private static func icon(_ id: String) -> SiteIcon? {
        if let i = lock.with({ icons[id] }) { return i }
        guard let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id), let i = SiteIcon(app: NSWorkspace.shared.icon(forFile: u.path)) else { return nil }
        lock.with { icons[id] = i }
        return i
    }
}

extension AppBar {
    // how wide the list gets. an app's as far from the next one as your finger likes, and the one you're on has room for its name
    static func reach(_ n: Int) -> Double { min(max(stripWidth, 150 + Double(n - 1) * 46), size.width) }
}
