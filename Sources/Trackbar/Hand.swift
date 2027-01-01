import Foundation

// turns one finger into hovers, presses and drags. no ui or hardware in here so --check can test it
struct Hand {
    struct Zone { var range: ClosedRange<Double>; var drags: Bool; var firm = false; var peeks = false; var taps = false; var width: Double { range.upperBound - range.lowerBound } }
    enum Out: Equatable { case show, hover(Int?), tick, press(Int, tapped: Bool), grab(Int), drag(Int, Double), drop(Int), half(Int), ease(Int), full(Int), free(Int), lift }   // half = pressed lightly to look. ease = changed your mind. full = and you meant it, on something you're sliding. free = eased off a slider, so you're back on the bar

    static let rest = 0.08       // hold this long and the bar shows up
    static let grabAfter = 0.18  // pause this long on a slider to grab it
    static let dwell = 0.1       // a light press counts once it's lasted this long, or every click would start with one
    static let loose = 0.1       // ease off a slider for this long and you're out of it. lifting's quicker than that
    static let calm = 0.06       // the firm ones want a push instead, but not one from sliding past
    // how far past an edge you go before it lets go of the one you're on. less for thin keys, or you'd be well into the next one
    static func sticky(_ z: Zone) -> Double { min(0.022, z.width * 0.25) }
    // lift and tap about the same spot, and you get the one you were on. only keys, the wide ones are easy enough to hit
    static func near(_ z: Zone) -> Double { min(0.09, max(z.width * 0.75, 0.02)) }

    private(set) var hover: Int?
    private(set) var grabbed: Int?
    private var kept: (i: Int, x: Double)?   // what you were on when you lifted
    private(set) var half: Int?  // the one you're having a look at
    private var softAt: Double?, looked = false, clicked = false
    private var firmed = false, freed = false, looseAt: Double?, owed = 0.0   // pressed the slider properly, then let go of it, and what you've slid while we wait to be sure
    private var touching = false, shown = false, wasShown = false, pressed = false
    private var t0 = 0.0, x0 = 0.0, x = 0.0, far = 0.0, stillX = 0.0, stillT = 0.0

    mutating func down(_ nx: Double, _ t: Double, shown up: Bool, _ zones: [Zone]) -> [Out] {
        touching = true; shown = up; wasShown = up; pressed = false; grabbed = nil; half = nil; softAt = nil; looked = false; clicked = false
        firmed = false; freed = false; looseAt = nil; owed = 0
        t0 = t; x0 = nx; x = nx; far = 0; stillX = nx; stillT = t
        defer { kept = nil }
        guard up else { hover = nil; return [] }
        if let k = kept, zones.indices.contains(k.i), !zones[k.i].drags || zones[k.i].taps, abs(nx - k.x) < Hand.near(zones[k.i]) { hover = k.i } else { hover = Hand.zone(nx, nil, zones) }
        // bar's already up, so landing on a slider means you want it
        if let h = hover, zones[h].drags, !zones[h].firm { grabbed = h; return [.show, .hover(h), .grab(h)] }
        return [.show, .hover(hover)]
    }

    // push = you're pressing a bit harder than just resting there. nil if the trackpad can't tell
    // soft = you're part of the way to a click. held = still pressing as hard as it takes to hold a slider
    mutating func move(_ nx: Double, _ t: Double, push: Bool? = nil, soft: Bool = false, held: Bool? = nil, _ zones: [Zone]) -> [Out] {
        guard touching else { return [] }
        let dx = nx - x
        x = nx
        far = max(far, abs(nx - x0))
        if let g = grabbed {
            if abs(nx - stillX) > 0.012 { stillX = nx; stillT = t }
            // the ones you can look at go by the looking
            let peeks = zones[g].peeks, on = zones[g].taps || (peeks ? soft : held ?? true)   // the apps stay open till you lift. easing off a bit isn't picking one
            if !peeks, held == true { firmed = true }
            if on || !firmed || held == nil {
                looseAt = nil
                let d = dx + owed; owed = 0
                return (d == 0 ? [] : [.drag(g, d)]) + squeeze(t, soft, zones)
            }
            // easing off. don't move it meanwhile, or the volume would go with you as you slide away
            owed += dx
            if looseAt == nil { looseAt = t }
            let out = squeeze(t, soft, zones)
            guard t - looseAt! >= Hand.loose else { return out }
            grabbed = nil; firmed = false; looseAt = nil; owed = 0
            freed = true; looked = true
            return out + [.free(g)]
        }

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
        if z != hover { if let h = half { half = nil; looked = true; out.append(.ease(h)) }; hover = z; out += [.hover(z), .tick] }
        if abs(nx - stillX) > 0.012 { stillX = nx; stillT = t }
        // the apps take a press of their own. resting there is only reading the name
        // once you've let go of one, only a press gets you another. or resting would put you straight back in
        let press = freed ? held == true : hover.flatMap { zones[$0].firm ? push : nil }
        if let h = hover, zones[h].drags, !(pressed && zones[h].taps), press.map({ $0 && t - stillT >= Hand.calm }) ?? (!zones[h].taps && t - stillT >= Hand.grabAfter) { grabbed = h; firmed = !zones[h].peeks && held == true; out.append(.grab(h)) }
        return out + squeeze(t, soft, zones)
    }

    private mutating func squeeze(_ t: Double, _ soft: Bool, _ zones: [Zone]) -> [Out] {
        guard soft else {
            softAt = nil; clicked = false
            guard let h = half else { return [] }
            half = nil; looked = true
            return [.ease(h)]
        }
        if softAt == nil { softAt = t }
        guard half == nil, !pressed, !clicked, shown, let i = grabbed ?? hover, zones[i].peeks, t - max(softAt!, stillT) >= Hand.dwell else { return [] }
        half = i; firmed = true
        return [.half(i)]
    }

    mutating func press(_ zones: [Zone]) -> [Out] {
        if touching, let g = grabbed, zones[g].peeks { half = nil; clicked = true; firmed = true; return [.full(g)] }
        guard touching, shown, grabbed == nil, let h = hover, !zones[h].drags || zones[h].firm || freed else { return [] }
        if zones[h].drags { grabbed = h; firmed = !zones[h].peeks; return [.grab(h)] }   // a whole click is definitely enough
        pressed = true; half = nil
        return [.press(h, tapped: false)]
    }

    mutating func up(_ t: Double, cancelled: Bool, _ zones: [Zone]) -> [Out] {
        guard touching else { return [] }
        touching = false
        if let h = hover, shown, !cancelled, grabbed == nil { kept = (h, x) }
        defer { grabbed = nil; hover = nil; half = nil }
        let ease = half.map { [Out.ease($0)] } ?? []   // looking isn't choosing
        if let g = grabbed { return ease + [.drop(g), .lift] }
        // a tap only counts if you could see what you were tapping
        if !cancelled, wasShown, !pressed, !looked, half == nil, t - t0 < 0.3, far < 0.03, let h = hover, !zones[h].drags || zones[h].taps { return [.press(h, tapped: true), .lift] }
        return ease + [.lift]
    }

    // the slider's folded up, so what are you on now?
    mutating func land(_ zones: [Zone]) -> Int? {
        stillX = x
        hover = Hand.zone(x, nil, zones)
        return hover
    }

    // the app switched under your finger. let go of whatever it was and find the new one
    mutating func swap(_ zones: [Zone]) -> Int? {
        grabbed = nil
        half = nil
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
