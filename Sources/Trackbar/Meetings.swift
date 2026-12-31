import AppKit
import EventKit

// the one that's about to start, if it's got a link. only for Do.q
enum Meetings {
    struct Meeting { let title: String, start: Date, link: URL, app: String }
    static let store = EKEventStore()
    private static var had: (all: [Meeting], at: Double) = ([], -999)

    static var allowed: Bool { EKEventStore.authorizationStatus(for: .event) == .fullAccess }
    static var asked: Bool { EKEventStore.authorizationStatus(for: .event) != .notDetermined }

    static func soon() -> Meeting? {
        guard allowed else { return nil }
        if now() - had.at > 30 {
            let t = Date(), e = store.events(matching: store.predicateForEvents(withStart: t - 900, end: t + 900, calendars: nil))
            had = (e.filter { !$0.isAllDay && $0.status != .canceled && $0.attendees?.first { $0.isCurrentUser }?.participantStatus != .declined }.compactMap { e in
                link([e.url?.absoluteString, e.location, e.notes]).map { Meeting(title: e.title ?? "your meeting", start: e.startDate, link: $0.url, app: $0.app) }
            }, now())
        }
        // five minutes before, till ten in. not if you're already on a call
        return Call.room != nil ? nil : had.all.filter { (-600...300).contains($0.start.timeIntervalSinceNow) }.min { abs($0.start.timeIntervalSinceNow) < abs($1.start.timeIntervalSinceNow) }
    }

    // only places we know are for meetings. an invite can have any link in it
    static let places = [("teams.microsoft.com", "com.microsoft.teams2"), ("teams.live.com", "com.microsoft.teams2"), ("zoom.us", "us.zoom.xos"), ("meet.google.com", ""), ("webex.com", "Cisco-Systems.Spark"), ("facetime.apple.com", "com.apple.FaceTime")]
    static func link(_ texts: [String?]) -> (url: URL, app: String)? {
        for case let t? in texts {
            for m in (try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue))?.matches(in: t, range: NSRange(t.startIndex..., in: t)) ?? [] {
                guard let u = m.url, u.scheme == "https", let h = u.host?.lowercased(), u.path.count > 1, !u.path.contains("meetingOptions"), let p = places.first(where: { h == $0.0 || h.hasSuffix("." + $0.0) }) else { continue }
                return (u, NSWorkspace.shared.urlForApplication(withBundleIdentifier: p.1) != nil ? p.1 : "com.apple.iCal")
            }
        }
        return nil
    }
}

enum NSWorkspaceFront { static var id: String? { NSWorkspace.shared.frontmostApplication?.bundleIdentifier } }
