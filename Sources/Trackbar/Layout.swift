import AppKit

// what you've changed about a bar. anything you haven't touched stays the way it came
struct Layout: Codable, Equatable {
    var keys: [String]?          // what's on it, in order
    var own: [OwnKey] = []       // shortcuts you added
    var call: [String]?          // what's on it while you're on a call in there

    subscript(call side: Bool) -> [String]? {
        get { side ? call : keys }
        set { if side { call = newValue } else { keys = newValue } }
    }
    // before there were two, the call keys were on there all the time. now they've got their own
    var split: Layout {
        guard call == nil, let keys, keys.contains(where: AppBar.callOnly.contains) else { return self }
        var l = self
        l.call = keys
        l.keys = keys.filter { !AppBar.callOnly.contains($0) }
        if l.keys == [] { l.keys = nil }
        return l
    }
}

// a shortcut you recorded. it's the key you pressed, not the letter, so it works the same on your keyboard
struct OwnKey: Codable, Equatable, Identifiable {
    var id = UUID().uuidString
    var name = ""
    var icon = ""                // empty = show the name
    var code: UInt16 = 0
    var flags: UInt64 = 0
    var shows = ""               // ⌘K, for you to read
    var emoji: String?           // or it just types this

    var control: Control {
        if let emoji { return AppBar.emoji(name, emoji, width: 50).with { $0.own = id } }
        let press = { [code, flags] in Do.key(CGKeyCode(code), CGEventFlags(rawValue: flags)) }
        return (icon.isEmpty ? Control.word(name, name, width: min(max(Control.wide(name), 60), 180), press) : .button(name, icon, press)).with { $0.own = id }
    }
}

extension OwnKey {
    init(_ c: Character) { emoji = String(c); name = c.emojiName }
}

extension Character {
    // 1 and # are halfway to being emoji, so one on its own doesn't count
    var isEmoji: Bool { unicodeScalars.first.map { $0.properties.isEmojiPresentation || $0.properties.isEmoji && unicodeScalars.count > 1 } ?? false }
    var emojiName: String {
        let s = unicodeScalars, letters = s.compactMap { (0x1F1E6...0x1F1FF).contains($0.value) ? UnicodeScalar($0.value - 0x1F1E6 + 65) : nil }
        if letters.count == 2, let flag = Locale.current.localizedString(forRegionCode: String(String.UnicodeScalarView(letters))) { return flag }
        return s.first?.properties.name?.capitalized ?? "Emoji"
    }
}

// an app you made a bar for
struct OwnApp: Codable, Equatable { var id: String, name: String }

extension AppBar {
    // --- on a call ---
    static let callOnly: Set<String> = ["Mute Mic", "Camera", "Raise Hand", "Share Screen", "Leave"]
    // what it comes with for a call. everybody else's stays the same till you change it
    static let onCall = ["Teams": ["Mute Mic", "Camera", "Raise Hand", "Share Screen", "Leave", "Activity", "Chat", "Calendar"]]
    // can you be on a call in there? any app you added yourself might be zoom
    var talks: Bool { !apps.isEmpty && (["Teams", "WhatsApp", "Dia", "Chrome", "Safari", "Arc"].contains(id) || !AppBar.all.contains { $0.id == id }) }
    // self has to be the one it came with
    func calling(_ l: Layout, edit: Int = 0) -> AppBar { arranged(Layout(keys: l.call ?? AppBar.onCall[id] ?? l.keys, own: l.own), edit: edit) }

    // keys any bar can have
    static let shared: [Control] = everywhere.controls[..<everywhere.mine] + [
        .button("Spotlight", NSImage.touchBarSearchTemplateName) { Do.key(49, .maskCommand) },
        .button("Screenshot", "camera.viewfinder") { Do.key("5", [.maskCommand, .maskShift]) },
        .button("Emoji", "face.smiling") { Do.key(49, [.maskCommand, .maskControl]) },
        .button("Lock Screen", "lock") { Do.key("q", [.maskCommand, .maskControl]) },
        .button("Undo", "arrow.uturn.backward") { Do.key("z", .maskCommand) },
        .button("Redo", "arrow.uturn.forward") { Do.key("z", [.maskCommand, .maskShift]) }.join,
        .button("Copy", "document.on.document") { Do.key("c", .maskCommand) },
        .button("Paste", "document.on.clipboard") { Do.key("v", .maskCommand) }.join,
    ]

    // everything you could put on this bar, its own first
    func pool(_ own: [OwnKey] = []) -> [Control] {
        var seen = Set(AppBar.strip.map(\.id)), all: [Control] = [], gone = true
        // your emoji go with the ones it came with, or together if it didn't come with any
        var ours = controls[..<mine] + extras
        let last = ours.lastIndex(where: \.isEmoji), like = last.map { ours[$0] }, faces = own.filter { $0.emoji != nil }
        ours.insert(contentsOf: faces.enumerated().map { i, k in k.control.with { $0.width = like?.width ?? 50; $0.joined = like?.joined ?? (i > 0) } }, at: last.map { $0 + 1 } ?? ours.endIndex)
        for var c in ours + own.filter({ $0.emoji == nil }).map(\.control) + AppBar.shared {
            guard seen.insert(c.id).inserted else { gone = true; continue }
            if gone { c.joined = false }   // the one it hung on to isn't here
            gone = false
            all.append(c)
        }
        return all
    }

    // your version of it. self has to be the one it came with
    func arranged(_ l: Layout, edit: Int = 0) -> AppBar {
        var b = self
        if let keys = l.keys {
            // keys that came as one piece stay one piece, as long as they're still next to each other
            var piece: [String: Int] = [:], all: [String: Control] = [:]
            for (i, c) in pool(l.own).enumerated() { piece[c.id] = c.joined && i > 0 ? piece.values.max() ?? 0 : i; all[c.id] = c }
            var last: Int?
            let cs = keys.compactMap { all[$0] }.map { c in c.with { $0.joined = piece[c.id] == last; last = piece[c.id] } }
            b = AppBar(name: name, apps: apps, id: id, controls: cs, extras: extras)
        }
        b.edit = edit
        return b
    }
}
