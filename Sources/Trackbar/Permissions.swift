import SwiftUI

// everything macOS wants a yes for, in one place. the welcome and the settings both show this
@Observable final class Permissions {
    static let shared = Permissions()
    enum State { case on, off, ask, closed }   // off = you said no, and then macOS never asks again. closed = it isn't running, so macOS won't say

    // the apps we read things from. everybody else only gets keys pressed, and that's just Accessibility
    static let bars: [AppBar] = [.finder, .dia, .chrome, .safari, .arc, .word, .powerpoint, .excel, .music, .spotify]
    let apps: [AppBar] = bars.filter { $0.url != nil }
    private(set) var states: [String: State] = [:]   // by bundle id
    private(set) var asking: String?
    private(set) var busy = false
    private(set) var access = AXIsProcessTrusted()
    private(set) var calendar = Permissions.day   // for joining meetings. nothing else needs it
    private static var day: State { Meetings.allowed ? .on : Meetings.asked ? .off : .ask }

    func state(_ b: AppBar) -> State { states[b.apps[0]] ?? .closed }
    // a no is an answer too, so only the ones you haven't been asked about
    var waiting: [AppBar] { apps.filter { [.ask, .closed].contains(state($0)) } }
    var done: Bool { access && waiting.isEmpty && calendar != .ask }

    private init() {
        for id in Permissions.remembered { states[id] = .on }
    }

    // --- looking. never makes macOS ask ---
    @MainActor func refresh() async {
        guard !posed else { return }
        access = AXIsProcessTrusted()
        calendar = Permissions.day
        guard !busy else { return }
        let ids = apps.map { $0.apps[0] }
        let new = await withCheckedContinuation { c in
            Permissions.looks.async { c.resume(returning: ids.map { ($0, Permissions.look($0)) }) }
        }
        for (id, s) in new { note(id, s) }
    }
    private func note(_ id: String, _ s: State) {
        if s == .closed, states[id] != nil { return }   // what we knew before it quit still goes
        if states[id] != s { states[id] = s }
        var r = Permissions.remembered
        if s == .on ? r.insert(id).inserted : r.remove(id) != nil { Permissions.remembered = r }
    }

    // --- asking ---
    // one after the other, then the one switch macOS makes you flip yourself
    @MainActor func allowAll() {
        guard !busy else { return }
        busy = true
        Task {
            for b in waiting { await ask(b) }
            if calendar == .ask { await askCalendar() }
            busy = false
            access = AXIsProcessTrusted()
            if !access { openAccess() }
        }
    }
    @MainActor func allowCalendar() {
        guard !busy else { return }
        if calendar == .off { return Permissions.settings("Privacy_Calendars") }
        busy = true
        Task { await askCalendar(); busy = false }
    }
    @MainActor private func askCalendar() async {
        asking = "calendar"
        defer { asking = nil }
        NSApp.activate(ignoringOtherApps: true)
        _ = try? await Meetings.store.requestFullAccessToEvents()
        calendar = Permissions.day
    }
    @MainActor func allow(_ b: AppBar) {
        guard !busy else { return }
        if state(b) == .off { return Permissions.settings("Privacy_Automation") }
        busy = true
        Task { await ask(b); busy = false }
    }
    @MainActor private func ask(_ b: AppBar) async {
        let id = b.apps[0]
        asking = id
        defer { asking = nil }
        // macOS only asks about apps that are running. so open it out of sight, and close it again after
        var ours: NSRunningApplication?
        if !Do.running(id), let u = b.url {
            let c = NSWorkspace.OpenConfiguration()
            c.activates = false; c.hides = true; c.addsToRecentItems = false
            ours = try? await NSWorkspace.shared.openApplication(at: u, configuration: c)
            for _ in 0..<100 where ours?.isFinishedLaunching == false { try? await Task.sleep(for: .milliseconds(100)) }
        }
        let s = await withCheckedContinuation { c in
            Permissions.asks.async { c.resume(returning: Permissions.look(id, ask: true)) }
        }
        note(id, s)
        if let ours, !ours.isActive, ours.isHidden { ours.terminate() }   // unless you've started using it
    }

    func openAccess() {
        _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): false] as CFDictionary)   // gets us into the list
        Permissions.settings("Privacy_Accessibility")
    }
    private static func settings(_ page: String) {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?\(page)")!)
    }

    // --- for the scripts ---
    private static let looks = DispatchQueue(label: "permissions", qos: .userInitiated)
    private static let asks = DispatchQueue(label: "asking", qos: .userInitiated)   // sits here for as long as you take to answer
    private static let lock = Lock()
    private static var good: [String: Double] = [:]
    private static var asked: Set<String> = []

    // ask = shows the question, and waits for you however long it takes. never on main
    // just looking is meant to be instant, but every so often macOS never answers. and everything you press waits in line behind this. so it gets a second
    static func look(_ app: String, ask: Bool = false) -> State {
        ask ? answer(app, ask: true) : patient.wait(app, 1) { answer(app, ask: false) } ?? .closed
    }
    private static let patient = Patient<State>()
    private static func answer(_ app: String, ask: Bool) -> State {
        let target = NSAppleEventDescriptor(bundleIdentifier: app)
        // d only borrows target's memory, so keep target around until we're done
        return withExtendedLifetime(target) {
            guard var d = target.aeDesc?.pointee else { return .closed }
            return state(AEDeterminePermissionToAutomateTarget(&d, typeWildCard, typeWildCard, ask))
        }
    }
    static func state(_ s: OSStatus) -> State {
        switch s {
        case noErr: .on
        case OSStatus(errAEEventNotPermitted): .off
        case -1744: .ask   // errAEEventWouldRequireUserConsent
        default: .closed
        }
    }
    // a script gives up after a second or two, and macOS takes its question away with it. so no script runs before you've said yes,
    // and the question gets asked on its own, once, with no clock on it
    static func check(_ app: String) -> State {
        if lock.with({ good[app] ?? 0 }) > now() { return .on }
        let s = look(app)
        if s == .on { lock.with { good[app] = now() + 2 } }
        if s == .ask, lock.with({ asked.insert(app).inserted }) { asks.async { _ = look(app, ask: true) } }
        return s
    }

    // the ones you allowed, for when they're closed. macOS goes by who signed us, so we do too. unsigned, that's every new build
    private static let build: String = {
        var me: SecCode?, disk: SecStaticCode?, need: SecRequirement?, text: CFString?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me, SecCodeCopyStaticCode(me, [], &disk) == errSecSuccess, let disk,
              SecCodeCopyDesignatedRequirement(disk, [], &need) == errSecSuccess, let need, SecRequirementCopyString(need, [], &text) == errSecSuccess else { return "" }
        return text as String? ?? ""
    }()
    private static var remembered: Set<String> {
        get { UserDefaults.standard.string(forKey: "allowedBuild") == build ? Set(UserDefaults.standard.stringArray(forKey: "allowed") ?? []) : [] }
        set { UserDefaults.standard.set(build, forKey: "allowedBuild"); UserDefaults.standard.set(Array(newValue), forKey: "allowed") }
    }

    // for --shot
    @ObservationIgnored private var posed = false
    func pose(_ s: [String: State], access: Bool) { posed = true; states = s; self.access = access; calendar = access ? .on : .ask }
}

// asks something that might never come back. you get the answer, or what it said last time. nil if it's never said anything
final class Patient<T> {
    private let lock = Lock(), q = DispatchQueue(label: "patient", qos: .userInitiated, attributes: .concurrent)
    private var last: [String: T] = [:], stuck: [String: Double] = [:]
    func wait(_ key: String, _ s: Double, _ f: @escaping () -> T) -> T? {
        // still waiting on that one. try again in a while, but don't collect a pile of them
        if let t = lock.with({ stuck[key] }), now() - t < 30 { return lock.with { last[key] } }
        let g = DispatchSemaphore(value: 0)
        q.async { [self] in
            let r = f()
            lock.with { last[key] = r; stuck[key] = nil }
            g.signal()
        }
        if g.wait(timeout: .now() + s) == .timedOut { lock.with { stuck[key] = now() } }
        return lock.with { last[key] }
    }
}

// Accessibility on top, then every app
struct PermissionsList: View {
    private var p: Permissions { .shared }
    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                Image(systemName: "accessibility").font(.system(size: 24)).foregroundStyle(.tint).frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Accessibility").fontWeight(.semibold)
                    Text("Keeps your cursor still while you slide").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                status(p.access ? .on : .off, "Accessibility", asking: false) { p.openAccess() }
            }
            HStack(spacing: 12) {
                Image(systemName: "calendar").font(.system(size: 22)).foregroundStyle(.tint).frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Calendar").fontWeight(.semibold)
                    Text("Joins your next meeting from the Next key").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                status(p.calendar, "Calendar", asking: p.asking == "calendar") { p.allowCalendar() }
            }
            Divider()
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 32), GridItem(.flexible())], spacing: 8) {
                ForEach(p.apps) { b in
                    HStack(spacing: 10) {
                        BarIcon(bar: b, size: 26)
                        Text(b.name)
                        Spacer(minLength: 4)
                        status(p.state(b), b.name, asking: p.asking == b.apps[0]) { p.allow(b) }
                    }
                    .frame(height: 28)
                }
            }
        }
        .task {
            while !Task.isCancelled {
                await p.refresh()
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    @ViewBuilder private func status(_ s: Permissions.State, _ name: String, asking: Bool, _ go: @escaping () -> Void) -> some View {
        if asking { ProgressView().controlSize(.small).accessibilityLabel("Asking about \(name)") }
        else if s == .on { Image(systemName: "checkmark.circle.fill").font(.system(size: 18)).foregroundStyle(.green).accessibilityLabel("\(name) allowed") }
        else { Button(s == .off ? "Open Settings" : "Allow", action: go).disabled(p.busy).accessibilityLabel(s == .off ? "Open Settings for \(name)" : "Allow \(name)") }
    }
}
