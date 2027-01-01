import AppKit
import SQLite3

// the little picture for a tab
struct SiteIcon: Equatable {
    let image: NSImage
    let back: Backing   // some are all black or all white with nothing behind them, and they'd vanish on a key
    enum Backing { case none, light, dark }
    static func == (a: SiteIcon, b: SiteIcon) -> Bool { a.image === b.image }

    init?(_ image: NSImage?) {
        guard let image, image.isValid, image.size.width > 0 else { return nil }
        self.image = image
        back = SiteIcon.backing(image)
    }

    // an app's icon already comes with its own back
    init?(app i: NSImage?) { guard let i, i.isValid else { return nil }; image = i; back = .none }

    private static func backing(_ image: NSImage) -> Backing {
        let n = 8
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: n, pixelsHigh: n, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                         isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return .none }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(in: NSRect(x: 0, y: 0, width: n, height: n))
        NSGraphicsContext.restoreGraphicsState()
        var light = 0.0, solid = 0.0
        for i in 0..<n * n {
            guard let c = rep.colorAt(x: i % n, y: i / n)?.usingColorSpace(.deviceRGB) else { continue }
            solid += c.alphaComponent
            light += c.alphaComponent * (0.3 * c.redComponent + 0.6 * c.greenComponent + 0.1 * c.blueComponent)
        }
        guard solid > 0, solid < Double(n * n) * 0.93 else { return .none }
        return light / solid < 0.35 ? .light : light / solid > 0.9 ? .dark : .none
    }

    // --- chrome, and everything built on it, keeps these in a file. we only read it, and nothing's downloaded. all on Do.q ---
    private static var kept: [String: (icon: SiteIcon?, own: Bool, at: Double)] = [:]

    // folder = where the browser keeps its profiles, inside Application Support
    static func find(_ urls: [String], in folder: String) -> [SiteIcon?] {
        if kept.count > 800 { kept = [:] }
        // a new page takes a moment to get its icon, so ask again now and then. some change too, like a calendar's
        var want = Set(urls.filter { u in u.hasPrefix("http") && kept[u].map { now() - $0.at > ($0.own ? 300 : 5) } ?? true })
        if !want.isEmpty {
            let files = SiteIcon.files(folder).compactMap(open)
            defer { files.forEach { sqlite3_close($0) } }
            for exact in [true, false] {   // that page's own icon, or anything from the same site
                for db in files {
                    for u in want where exact || kept[u]?.icon == nil { if let i = read(db, u, exact) { kept[u] = (i, exact, now()); want.remove(u) } }
                }
            }
            for u in want { kept[u] = (kept[u]?.icon, kept[u]?.own ?? false, now()) }
        }
        return urls.map { kept[$0]?.icon }
    }

    private static func files(_ folder: String) -> [URL] {
        guard let home = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appending(path: folder),
              let profiles = try? FileManager.default.contentsOfDirectory(at: home, includingPropertiesForKeys: nil) else { return [] }
        return profiles.map { $0.appending(path: "Favicons") }.filter { FileManager.default.fileExists(atPath: $0.path) }
            .sorted { a, _ in a.path.hasSuffix("/Default/Favicons") }
    }

    // the browser keeps it locked while it's open. immutable = don't lock, don't write, just look
    private static func open(_ file: URL) -> OpaquePointer? {
        var db: OpaquePointer?
        guard sqlite3_open_v2(file.absoluteString + "?immutable=1", &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK else { sqlite3_close(db); return nil }
        return db
    }

    static func read(_ db: OpaquePointer?, _ url: String, _ exact: Bool) -> SiteIcon? {
        var from = url, to = url
        if !exact {
            guard let u = URLComponents(string: url), let s = u.scheme, let h = u.host else { return nil }
            from = "\(s)://\(h)" + (u.port.map { ":\($0)" } ?? "")
            to = from + "0"   // the next letter after /
            from += "/"
        }
        var q: OpaquePointer?
        let sql = "select b.image_data from icon_mapping m join favicon_bitmaps b on b.icon_id = m.icon_id where \(exact ? "m.page_url = ?1" : "m.page_url >= ?1 and m.page_url < ?2") and length(b.image_data) > 0 order by b.width desc, b.last_updated desc limit 1"
        guard sqlite3_prepare_v2(db, sql, -1, &q, nil) == SQLITE_OK else { return nil }
        defer { sqlite3_finalize(q) }
        let copy = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
        sqlite3_bind_text(q, 1, from, -1, copy)
        if !exact { sqlite3_bind_text(q, 2, to, -1, copy) }
        guard sqlite3_step(q) == SQLITE_ROW, let bytes = sqlite3_column_blob(q, 0) else { return nil }
        return SiteIcon(NSImage(data: Data(bytes: bytes, count: Int(sqlite3_column_bytes(q, 0)))))
    }
}
