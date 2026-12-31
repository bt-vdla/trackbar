import AppKit

// an app's color, straight off its icon. only for Do.q
enum Tint {
    private static var kept: [String: UInt32] = [:]
    static let plain: UInt32 = 0x5A5A5E   // black and white icons

    static func of(_ app: String) -> UInt32 {
        if let c = kept[app] { return c }
        guard let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) else { return plain }
        let c = color(NSWorkspace.shared.icon(forFile: u.path))
        kept[app] = c
        return c
    }

    // the color there's most of, and the stronger the better. averaging them all just gives you mud
    static func color(_ image: NSImage) -> UInt32 {
        let n = 48
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                         isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return plain }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
        NSGraphicsContext.restoreGraphicsState()
        var bins = [(w: Double, r: Double, g: Double, b: Double)](repeating: (0, 0, 0, 0), count: 24), all = 0.0
        for i in 0..<n * n {
            guard let c = rep.colorAt(x: i % n, y: i / n)?.usingColorSpace(.deviceRGB), c.alphaComponent > 0.5 else { continue }
            all += 1
            let w = pow(c.saturationComponent, 1.5) * c.brightnessComponent
            guard c.saturationComponent > 0.25, c.brightnessComponent > 0.2 else { continue }
            let k = min(Int(c.hueComponent * 24), 23)
            bins[k].w += w; bins[k].r += w * c.redComponent; bins[k].g += w * c.greenComponent; bins[k].b += w * c.blueComponent
        }
        // neighbours count too, or a gradient splits its own vote
        guard let k = bins.indices.max(by: { a, b in sum(a) < sum(b) }), sum(k) > all * 0.03, bins[k].w > 0 else { return plain }
        func sum(_ i: Int) -> Double { bins[i].w + 0.5 * (bins[(i + 1) % 24].w + bins[(i + 23) % 24].w) }
        let b = bins[k]
        return readable(b.r / b.w, b.g / b.w, b.b / b.w)
    }
    // dark enough for white words
    static func readable(_ r: Double, _ g: Double, _ b: Double) -> UInt32 {
        var k = 1.0
        while k > 0.3, contrast(r * k, g * k, b * k) < 3.6 { k -= 0.03 }
        return UInt32(r * k * 255) << 16 | UInt32(g * k * 255) << 8 | UInt32(b * k * 255)
    }
    static func contrast(_ r: Double, _ g: Double, _ b: Double) -> Double {
        func l(_ v: Double) -> Double { v <= 0.03928 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
        return 1.05 / (0.2126 * l(r) + 0.7152 * l(g) + 0.0722 * l(b) + 0.05)
    }
}
