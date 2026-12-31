import Foundation

// what you tend to do after what. it's only the names of trackbar's own keys and of your apps, counted, and it never leaves your Mac. only for Do.q
enum Habits {
    typealias Counts = [String: [String: Double]]
    private static let d = UserDefaults.standard
    private static var keys = d.dictionary(forKey: "habits") as? [String: Counts] ?? [:]     // app, then what came before, then what came next
    private static var places = d.dictionary(forKey: "places") as? Counts ?? [:]
    private static var latest: [String: (key: String, at: Double)] = [:]
    private static var saving = false
    static var on = true

    // never offers these, however often you do them. you'd hit it by accident once and hate us
    static func fine(_ k: String) -> Bool { !["Leave", "Delete", "Decline", "Delete Cells", "Mute Me", "Stop", "Lock Screen"].contains(k) }

    static func did(_ c: Control) {
        guard c.own == nil, c.kind == .button, !c.isEmoji, let app = NSWorkspaceFront.id else { return }
        did(c.id, in: app)
    }
    static func did(_ k: String, in app: String) {
        let before = last(in: app, within: 120) ?? ""
        latest[app] = (k, now())
        guard on, fine(k) else { return }
        keys[app, default: [:]][before] = add(k, to: keys[app]?[before] ?? [:])
        save()
    }
    static func went(_ from: String, _ to: String) {
        guard on else { return }
        places[from] = add(to, to: places[from] ?? [:])
        save()
    }
    static func last(in app: String, within s: Double) -> String? { latest[app].flatMap { now() - $0.at < s ? $0.key : nil } }
    static func next(in app: String) -> (String, Double)? { on ? best(keys[app]?[last(in: app, within: 120) ?? ""] ?? [:], least: 3, sure: 0.45) : nil }
    static func place(after app: String) -> (String, Double)? { on ? best(places[app] ?? [:], least: 5, sure: 0.5) : nil }
    static func forget() { keys = [:]; places = [:]; latest = [:]; save() }

    // old habits fade, so it keeps up when you change
    static func add(_ k: String, to c: [String: Double]) -> [String: Double] {
        var c = c
        if c.values.reduce(0, +) >= 40 { c = c.mapValues { $0 / 2 }.filter { $0.value >= 0.5 } }
        c[k, default: 0] += 1
        return c
    }
    // only if you've done it a few times, and most of the time
    static func best(_ c: [String: Double], least: Double, sure: Double) -> (String, Double)? {
        let all = c.values.reduce(0, +)
        guard let b = c.max(by: { ($0.value, $1.key) < ($1.value, $0.key) }), b.value >= least, b.value / all >= sure else { return nil }
        return (b.key, b.value / all)
    }
    private static func save() {
        guard !saving else { return }
        saving = true
        Do.q.asyncAfter(deadline: .now() + 2) { saving = false; d.set(keys, forKey: "habits"); d.set(places, forKey: "places") }
    }
}
