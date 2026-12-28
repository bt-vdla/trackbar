import SwiftUI

// album art plus one color pulled out of it
struct Cover: Equatable {
    let key: String
    let image: NSImage
    let tint: Color
    static func == (a: Cover, b: Cover) -> Bool { a.key == b.key }

    init?(_ key: String, _ image: NSImage) {
        guard image.isValid, image.size.width > 0 else { return nil }
        self.key = key; self.image = image
        tint = Cover.color(image)
    }

    // --- cache. all of this stays on Do.q ---
    static var arrived: () -> Void = {}   // called on main
    private static var kept: [Cover] = []
    private static var asked: [String: Double] = [:]
    private static let net: URLSession = {
        let c = URLSessionConfiguration.ephemeral
        c.timeoutIntervalForRequest = 6
        return URLSession(configuration: c)
    }()

    // nil while it's loading or if there isn't one. tries again now and then, in case you were offline
    private static func find(_ key: String, _ load: () -> Void) -> Cover? {
        if let c = kept.first(where: { $0.key == key }) { return c }
        guard !key.isEmpty, now() - (asked[key] ?? -99) > 8 else { return nil }
        if asked.count > 200 { asked = [:] }
        asked[key] = now()
        load()
        return kept.first { $0.key == key }
    }
    private static func keep(_ c: Cover?) {
        guard let c else { return }
        kept = [c] + kept.prefix(11)
    }

    // spotify hands over a link. only ever fetch it from spotify's own image servers
    static func from(url: String) -> Cover? {
        find(url) {
            guard let u = URL(string: url), u.scheme == "https", let h = u.host, h.hasSuffix(".scdn.co") || h.hasSuffix(".spotifycdn.com") else { return }
            net.dataTask(with: u) { d, r, _ in
                guard let d, d.count < 8_000_000, (r as? HTTPURLResponse)?.statusCode == 200 else { return }
                Do.q.async {
                    keep(NSImage(data: d).flatMap { Cover(url, $0) })
                    DispatchQueue.main.async { arrived() }
                }
            }.resume()
        }
    }
    static func from(id: String, _ data: () -> Data?) -> Cover? {
        find(id) { keep(data().flatMap { NSImage(data: $0) }.flatMap { Cover(id, $0) }) }
    }

    // the loudest color wins, not the average. averages are always brown
    private static func color(_ image: NSImage) -> Color {
        let n = 12
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                         isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return ink }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
        NSGraphicsContext.restoreGraphicsState()
        var best: NSColor?, top = 0.0
        for i in 0..<n * n {
            guard let c = rep.colorAt(x: i % n, y: i / n)?.usingColorSpace(.deviceRGB) else { continue }
            let s = c.saturationComponent * c.brightnessComponent
            if s > top { top = s; best = c }
        }
        guard let b = best, top > 0.15 else { return ink }   // black and white cover
        return Color(nsColor: NSColor(name: nil) { a in
            let dark = a.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            return NSColor(hue: b.hueComponent, saturation: min(b.saturationComponent, dark ? 0.7 : 0.95),
                           brightness: dark ? max(b.brightnessComponent, 0.9) : min(b.brightnessComponent, 0.72), alpha: 1)
        })
    }
}
