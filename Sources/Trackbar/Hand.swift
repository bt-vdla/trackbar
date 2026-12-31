import Foundation

// turns one finger into hovers, presses and drags. no ui or hardware in here so --check can test it
struct Hand {
    struct Zone { var range: ClosedRange<Double>; var drags: Bool; var firm = false; var width: Double { range.upperBound - range.lowerBound } }
    enum Out: Equatable { case show, hover(Int?), tick, press(Int, tapped: Bool), grab(Int), drag(Int, Double), drop(Int), lift }

    static let rest = 0.08       // hold this long and the bar shows up
    static let grabAfter = 0.18  // pause this long on a slider to grab it
    static let calm = 0.06       // the firm ones want a push instead, but not one from sliding past
    // how far past an edge you go before it lets go of the one you're on. less for thin keys, or you'd be well into the next one
    static func sticky(_ z: Zone) -> Double { min(0.022, z.width * 0.25) }
    // lift and tap about the same spot, and you get the one you were on. only keys, the wide ones are easy enough to hit
    static func near(_ z: Zone) -> Double { min(0.09, max(z.width * 0.75, 0.02)) }

    private(set) var hover: Int?
    private(set) var grabbed: Int?
    private var kept: (i: Int, x: Double)?   // what you were on when you lifted
    private var touching = false, shown = false, wasShown = false, pressed = false
    private var t0 = 0.0, x0 = 0.0, x = 0.0, far = 0.0, stillX = 0.0, stillT = 0.0

    mutating func down(_ nx: Double, _ t: Double, shown up: Bool, _ zones: [Zone]) -> [Out] {
        touching = true; shown = up; wasShown = up; pressed = false; grabbed = nil
        t0 = t; x0 = nx; x = nx; far = 0; stillX = nx; stillT = t
        defer { kept = nil }
        guard up else { hover = nil; return [] }
        if let k = kept, zones.indices.contains(k.i), !zones[k.i].drags, abs(nx - k.x) < Hand.near(zones[k.i]) { hover = k.i } else { hover = Hand.zone(nx, nil, zones) }
        // bar's already up, so landing on a slider means you want it
        if let h = hover, zones[h].drags, !zones[h].firm { grabbed = h; return [.show, .hover(h), .grab(h)] }
        return [.show, .hover(hover)]
    }

    // push = you're pressing a bit harder than just resting there. nil if the trackpad can't tell
    mutating func move(_ nx: Double, _ t: Double, push: Bool? = nil, _ zones: [Zone]) -> [Out] {
        guard touching else { return [] }
        let dx = nx - x
        x = nx
        far = max(far, abs(nx - x0))
        if let g = grabbed { return dx == 0 ? [] : [.drag(g, dx)] }

        var out: [Out] = []
        if !shown {
            guard t - t0 >= Hand.rest else { return [] }
            shown = true
            hover = Hand.zone(nx, nil, zones)
            stillX = nx; stillT = t
            out = [.show, .hover(hover)]
        }
        // tapping near the one you were on: stay on it until you really move
        let z = wasShown && far < 0.03 ? hover : Hand.zone(nx, hover, zones)
        if z != hover { hover = z; out += [.hover(z), .tick] }
        if abs(nx - stillX) > 0.012 { stillX = nx; stillT = t }
        if let h = hover, zones[h].drags, zones[h].firm && push != nil ? push! && t - stillT >= Hand.calm : t - stillT >= Hand.grabAfter { grabbed = h; out.append(.grab(h)) }
        return out
    }

    mutating func press(_ zones: [Zone]) -> [Out] {
        guard touching, shown, grabbed == nil, let h = hover, !zones[h].drags || zones[h].firm else { return [] }
        if zones[h].firm { grabbed = h; return [.grab(h)] }   // a whole click is definitely enough
        pressed = true
        return [.press(h, tapped: false)]
    }

    mutating func up(_ t: Double, cancelled: Bool, _ zones: [Zone]) -> [Out] {
        guard touching else { return [] }
        touching = false
        if let h = hover, shown, !cancelled { kept = (h, x) }
        defer { grabbed = nil; hover = nil }
        if let g = grabbed { return [.drop(g), .lift] }
        // a tap only counts if you could see what you were tapping
        if !cancelled, wasShown, !pressed, t - t0 < 0.3, far < 0.03, let h = hover, !zones[h].drags { return [.press(h, tapped: true), .lift] }
        return [.lift]
    }

    // the app switched under your finger. let go of whatever it was and find the new one
    mutating func swap(_ zones: [Zone]) -> Int? {
        grabbed = nil
        kept = nil
        wasShown = false   // you haven't seen this one, so lifting isn't a tap
        stillX = .infinity
        hover = touching && shown ? Hand.zone(x, nil, zones) : nil
        return hover
    }

    // the keys moved over while you weren't touching. tap again and you still get the one you were on
    mutating func keep(_ i: Int?) { kept = i.flatMap { i in kept.map { (i, $0.x) } } }

    // nearest zone, but you've got to get a bit past the edge to leave the one you're on
    static func zone(_ x: Double, _ old: Int?, _ zones: [Zone]) -> Int? {
        if let o = old, zones.indices.contains(o), x > zones[o].range.lowerBound - sticky(zones[o]), x < zones[o].range.upperBound + sticky(zones[o]) { return o }
        return zones.indices.min { gap(x, zones[$0]) < gap(x, zones[$1]) }
    }
    private static func gap(_ x: Double, _ z: Zone) -> Double { max(z.range.lowerBound - x, x - z.range.upperBound, 0) }
}
