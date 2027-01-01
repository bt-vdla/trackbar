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
    var choosing = false      // picking an app. go well below the strip and you've changed your mind
    var up = false            // the bar's on screen
    var open = false          // it's only just been used, so you can land a bit low
    private(set) var force = 0.0   // how hard the one we're following is pressing. about 50 for a rest, 150 for a click
    private(set) var feels = false // old trackpads never say
    var bottom = false        // strip's along the bottom edge instead. thumbs live there, so it's pickier
    private var landedOpen = false
    private(set) var owned: Set<Int32> = []
    private var seen: Set<Int32> = []
    private var lead: Int32?
    private var slid = false   // moved sideways, so you're definitely using it
    private var ours = false   // no doubt left. nothing gets the cursor back until you lift
    private var landed: (at: Double, x: Float, y: Float) = (0, 0, 0)
    private var others = 0
    private var otherMovedAt = -1.0, lastOwnedAt = -1.0, lastFrameAt = -1.0

    // one frame of fingers in, what it means for the bar out
    mutating func frame(_ fingers: [Finger], at t: Double, typing: Bool = false) -> Event? {
        var down = fingers.filter(\.down)
        if bottom { for i in down.indices { down[i].pad.pos.y = 1 - down[i].pad.pos.y } }   // same rules, upside down
        let ids = Set(down.map(\.id))
        // your eyes are on the bar, so don't be picky about where you land
        let top = open ? edge - 0.16 : edge
        for f in down where !seen.contains(f.id) && lead == nil {
            // thumbs brush the top edge while typing, and palms sit on the very sides
            if f.pad.pos.y > top, !typing, !bottom || down.count == 1, (0.01...0.99).contains(f.pad.pos.x) {
                if owned.isEmpty { landed = (t, f.pad.pos.x, f.pad.pos.y); slid = false; landedOpen = up }
                owned.insert(f.id)
            }
        }
        owned.formIntersection(ids)

        if let f = down.first(where: { owned.contains($0.id) }) {
            let fresh = t - landed.at < 0.25
            let dx = abs(f.pad.pos.x - landed.x), dy = abs(f.pad.pos.y - landed.y)
            // a thumb parked at the bottom doesn't count
            let working = down.filter { $0.pad.pos.y > 0.2 }
            let joined = working.contains { !seen.contains($0.id) }
            if dx > 0.04, dx > dy { slid = true }
            let scrolling = owned.count > 1 || (fresh && !slid && joined && working.count > 1)   // two fingers together
            let leaving = fresh && !slid && dy > 0.05 && dy > dx                                 // straight up or down, so mousing
            let gaveUp = !slid && dy > 0.25 && dy > dx * 2                                       // rested, then went off to mouse
            let thumb = bottom && !slid && down.count > 1   // just resting there while another finger points
            if scrolling || leaving || !grabbed && (gaveUp || thumb) || choosing && f.pad.pos.y < min(edge, landed.y) - 0.3 { owned = [] }
        }
        seen = ids
        if down.contains(where: { $0.pressure > 0 }) { feels = true }
        force = Double(down.first { $0.id == lead ?? owned.first }?.pressure ?? 0)

        let rest = down.filter { !owned.contains($0.id) }
        others = rest.count
        if rest.contains(where: { hypot($0.pad.vel.x, $0.pad.vel.y) > 0.03 }) { otherMovedAt = t }
        if !owned.isEmpty || t - lastOwnedAt >= 0.12 { ours = !owned.isEmpty && (grabbed || slid || (bottom ? landedOpen : t - landed.at >= 0.25)) }
        if !owned.isEmpty { lastOwnedAt = t }
        lastFrameAt = t

        if let l = lead {
            if owned.contains(l), let f = down.first(where: { $0.id == l }) { return .move(Strip.across(f)) }
            lead = nil
            return ids.contains(l) ? .cancel : .up
        }
        // down there, slide or rest a moment first, or every thumb would open it
        if let f = down.first(where: { owned.contains($0.id) }), !bottom || ours || t - landed.at >= 0.3 {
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
        return others == 0 && t - lastOwnedAt < 0.12   // leftovers right after lifting
    }
    func holdsMoves(_ t: Double) -> Bool { active(t) && (ours || (!bottom && t - otherMovedAt > 0.05)) }
    func holdsClicks(_ t: Double) -> Bool { active(t) && (ours || (!bottom && others == 0)) }
}
