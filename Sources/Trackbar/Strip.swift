import Foundation

struct MTPoint { var x: Float = 0; var y: Float = 0 }
struct MTReadout { var pos = MTPoint(); var vel = MTPoint() }

// one finger, laid out how the private framework hands it over. 96 bytes
struct Finger {
    var frame: Int32 = 0
    var timestamp: Double = 0
    var id: Int32 = 0
    var state: Int32 = 5      // 3 hovering, 4 landing, 5 touching, 6 lifting
    var fingerID: Int32 = 0
    var handID: Int32 = 0
    var pad = MTReadout()     // 0...1, y goes bottom to top
    var size: Float = 0
    var pressure: Float = 0
    var angle: Float = 0
    var majorAxis: Float = 0
    var minorAxis: Float = 0
    var mm = MTReadout()
    var zeroA: Int32 = 0
    var zeroB: Int32 = 0
    var density: Float = 0
    var down: Bool { (3...5).contains(state) }
}

// who owns the touch. a finger's ours only if it *landed* in the strip
struct Strip {
    enum Event: Equatable { case down(Double), move(Double), up, cancel }

    var edge: Float = 0.82    // above this = strip
    var grabbed = false       // holding a slider, so drifting out of the strip is fine
    private(set) var owned: Set<Int32> = []
    private var seen: Set<Int32> = []
    private var lead: Int32?
    private var landed: (at: Double, x: Float, y: Float) = (0, 0, 0)
    private var others = 0
    private var otherMovedAt = -1.0, lastOwnedAt = -1.0, lastFrameAt = -1.0

    mutating func frame(_ fingers: [Finger], at t: Double, typing: Bool = false) -> Event? {
        let down = fingers.filter(\.down)
        let ids = Set(down.map(\.id))
        for f in down where !seen.contains(f.id) {
            // thumbs brush the top edge while typing, and palms sit on the very sides
            if f.pad.pos.y > edge, !typing, (0.01...0.99).contains(f.pad.pos.x) {
                if owned.isEmpty { landed = (t, f.pad.pos.x, f.pad.pos.y) }
                owned.insert(f.id)
            }
        }
        // two fingers together = scrolling, not us. a thumb parked at the bottom doesn't count
        if !grabbed, !owned.isEmpty {
            let fresh = t - landed.at < 0.25
            let working = down.filter { $0.pad.pos.y > 0.2 }
            let joined = working.contains { !seen.contains($0.id) }
            if owned.count > 1 || (fresh && joined && working.count > 1) { owned = [] }
            // same if it heads straight up or down right after landing
            if fresh, let f = down.first(where: { owned.contains($0.id) }) {
                let dx = abs(f.pad.pos.x - landed.x), dy = abs(f.pad.pos.y - landed.y)
                if dy > 0.05, dy > dx { owned = [] }
            }
        }
        seen = ids
        owned.formIntersection(ids)
        // heading down before grabbing anything = just mousing. hand it back
        if !grabbed { for f in down where f.pad.pos.y < edge - 0.08 { owned.remove(f.id) } }

        let rest = down.filter { !owned.contains($0.id) }
        others = rest.count
        if rest.contains(where: { hypot($0.pad.vel.x, $0.pad.vel.y) > 0.03 }) { otherMovedAt = t }
        if !owned.isEmpty { lastOwnedAt = t }
        lastFrameAt = t

        if let l = lead {
            if owned.contains(l), let f = down.first(where: { $0.id == l }) { return .move(Strip.across(f)) }
            lead = nil
            return ids.contains(l) ? .cancel : .up
        }
        if let f = down.first(where: { owned.contains($0.id) }) {
            lead = f.id
            return .down(Strip.across(f))
        }
        return nil
    }

    // fingers can't really reach the last few %, so stretch it a bit
    static func across(_ f: Finger) -> Double { min(max((Double(f.pad.pos.x) - 0.05) / 0.9, 0), 1) }

    // if frames ever stop (sleep etc) let go, or the cursor would be stuck
    private func active(_ t: Double) -> Bool {
        if !owned.isEmpty { return t - lastFrameAt < 0.25 }
        return others == 0 && t - lastOwnedAt < 0.08   // leftovers right after lifting
    }
    func holdsMoves(_ t: Double) -> Bool { active(t) && t - otherMovedAt > 0.05 }
    func holdsClicks(_ t: Double) -> Bool { active(t) && others == 0 }
}
