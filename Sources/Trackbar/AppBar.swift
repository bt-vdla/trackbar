import Foundation

// what a control shows right now. read off the main thread
struct Reading: Equatable {
    var value = 0.0            // 0...1 for sliders
    var on = false             // swaps in the second icon
    var title = ""
    var by = ""                // artist
    var cover: Cover?
    var items: [String] = []   // for the picker
    var index = 0
    var seconds = 0.0          // song length
}

struct Control: Identifiable {
    enum Kind: Equatable {
        case button
        case slider(notches: Int)
        case song                    // slider that only commits when you let go
        case jog(every: Double)      // endless wheel. one step per this much of the strip
        case picker                  // slide, let go to pick
    }
    var name: String
    var icon: String
    var onIcon: String?
    var kind: Kind
    var width: Double            // how much room it gets next to the others
    var read: (() -> Reading)?
    var run: () -> Void = {}
    var write: (Double) -> Void = { _ in }
    var step: (Int) -> Void = { _ in }
    var id: String { name }
    var drags: Bool { kind != .button }

    static func button(_ name: String, _ icon: String, onIcon: String? = nil, isOn: (() -> Bool)? = nil, _ run: @escaping () -> Void) -> Control {
        Control(name: name, icon: icon, onIcon: onIcon, kind: .button, width: 1, read: isOn.map { f in { Reading(on: f()) } }, run: run)
    }
    static func slider(_ name: String, _ icon: String, notches: Int = 16, width: Double = 2, get: @escaping () -> Double, set: @escaping (Double) -> Void) -> Control {
        Control(name: name, icon: icon, kind: .slider(notches: notches), width: width, read: { Reading(value: get()) }, write: set)
    }
    static func song(_ name: String, get: @escaping () -> Reading, set: @escaping (Double) -> Void) -> Control {
        Control(name: name, icon: "music.note", kind: .song, width: 6, read: get, write: set)
    }
    static func jog(_ name: String, _ icon: String, every: Double = 0.03, width: Double = 4, _ step: @escaping (Int) -> Void) -> Control {
        Control(name: name, icon: icon, kind: .jog(every: every), width: width, step: step)
    }
    static func picker(_ name: String, get: @escaping () -> Reading, pick: @escaping (Int) -> Void) -> Control {
        Control(name: name, icon: "square.on.square", kind: .picker, width: 5, read: get, step: pick)
    }
}

// one bar for one app (or a few)
struct AppBar: Identifiable {
    var name: String
    var apps: [String]          // bundle ids
    var controls: [Control]
    var id: String { name }

    // add yours here. anything not listed gets the everywhere bar
    static let all: [AppBar] = [.everywhere, .spotify, .music, .chrome, .safari, .dia, .arc, .figma, .video]

    // nil = switched off for this app, the strip's just trackpad again
    static func `for`(_ app: String?, off: Set<String>) -> AppBar? {
        let b = all.first { $0.apps.contains(app ?? "") } ?? .everywhere
        return off.contains(b.id) ? nil : b
    }

    // where each control sits, as a fraction of the bar. the glass and the finger both use this
    static let size = CGSize(width: 612, height: 68)   // 9:1, same shape as the strip
    static let inset = 8.0, gap = 4.0
    var zones: [Hand.Zone] {
        let w = AppBar.size.width, total = controls.reduce(0) { $0 + $1.width }
        let room = w - 2 * AppBar.inset - AppBar.gap * Double(controls.count - 1)
        var x = AppBar.inset
        return controls.map { c in
            let cw = room * c.width / total
            defer { x += cw + AppBar.gap }
            return Hand.Zone(range: x / w ... (x + cw) / w, drags: c.drags)
        }
    }
}
