import SwiftUI
import UniformTypeIdentifiers
import ServiceManagement
import Carbon.HIToolbox

// everything you can change, in a proper window
final class SettingsWindow {
    static let general = "General", permissions = "Permissions", about = "About"
    private let film: Film, live: Model, help: () -> Void
    private var window: NSWindow?
    private var closing: NSObjectProtocol?
    init(film: Film, live: Model, help: @escaping () -> Void) { self.film = film; self.live = live; self.help = help }

    func open(at page: String? = nil) {
        if let page { Settings.shared.page = page }
        if window == nil {
            let w = make(at: page ?? SettingsWindow.general)
            window = w
            closing = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: w, queue: .main) { [weak self] _ in
                Settings.shared.trying = nil
                Settings.shared.onCall = false
                if let c = self?.closing { NotificationCenter.default.removeObserver(c) }
                self?.closing = nil
                self?.window = nil
                NSApp.goBack()
            }
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func make(at page: String = SettingsWindow.general) -> NSWindow {
        Settings.shared.page = page
        let host = NSHostingController(rootView: SettingsPages(film: film, live: live, help: help))
        host.sceneBridgingOptions = [.toolbars]
        let w = NSWindow(contentViewController: host)
        w.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
        w.title = "Trackbar Settings"
        w.titleVisibility = .hidden
        w.titlebarAppearsTransparent = true
        w.isReleasedWhenClosed = false
        w.setContentSize(SettingsPages.size)
        w.contentMinSize = CGSize(width: SettingsPages.size.width, height: 480)
        w.center()
        return w
    }
}

extension NSApplication {
    // only asks when it's you. logging out shouldn't have to wait for this
    func quit() {
        if Do.strip.sync(execute: { Call.ours }) {
            let ask = NSAlert()
            ask.messageText = "You're muted on a call"
            ask.informativeText = "Quitting Trackbar turns your mic back on."
            ask.addButton(withTitle: "Quit"); ask.addButton(withTitle: "Cancel")
            guard ask.runModal() == .alertFirstButtonReturn else { return }
        }
        terminate(nil)
    }
    // an app with no Dock icon can stay in front with no windows, and then the strip thinks that's where you are
    func goBack() {
        DispatchQueue.main.async { [self] in
            if isActive, !windows.contains(where: { $0.isVisible && $0.canBecomeMain }) { NSWorkspace.shared.menuBarOwningApplication?.activate() }
        }
    }
}

struct SettingsPages: View {
    static let size = CGSize(width: 990, height: 640)
    let film: Film, live: Model, help: () -> Void
    @Bindable private var s = Settings.shared
    private var at: String { s.page }
    init(film: Film, live: Model, help: @escaping () -> Void) { self.film = film; self.live = live; self.help = help }

    // only the ones you've got
    private var bars: [AppBar] { s.bars.filter { b in b.apps.isEmpty || b.apps.contains { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) != nil } } }

    var body: some View {
        NavigationSplitView {
            List(selection: $s.page) {
                Label { Text("General").foregroundStyle(.primary) } icon: { Image(systemName: "gearshape").foregroundStyle(.primary) }.tag(SettingsWindow.general)
                Label { Text("Permissions").foregroundStyle(.primary) } icon: { Image(systemName: "hand.raised").foregroundStyle(.primary) }.tag(SettingsWindow.permissions)
                Label { Text("About").foregroundStyle(.primary) } icon: { Image(systemName: "info.circle").foregroundStyle(.primary) }.tag(SettingsWindow.about)
                Section("Bars") {
                    ForEach(bars) { b in
                        Label { Text(b.title).foregroundStyle(s.off.contains(b.id) ? .secondary : .primary) } icon: { BarIcon(bar: b, size: 20) }.tag(b.id)
                    }
                    AddApp { s.page = $0 }.selectionDisabled()
                }
            }
            .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            if let b = s.bars.first(where: { $0.id == at }), let stock = s.stock.first(where: { $0.id == at }) {
                let call = s.onCall ? s.calls[at] : nil
                BarPage(b: call ?? b, stock: stock, live: live, call: call != nil) { s.page = SettingsWindow.general }.id(at + (call != nil ? " call" : ""))
            } else if at == SettingsWindow.permissions {
                PermissionsPage()
            } else if at == SettingsWindow.about {
                AboutPage()
            } else {
                GeneralPage(film: film, help: help)
            }
        }
        .toolbar {
            ToolbarSpacer(.flexible)   // or it sits next to the sidebar
            ToolbarItem { Button("Quit Trackbar") { NSApp.quit() } }
        }
        .frame(minWidth: SettingsPages.size.width, maxWidth: .infinity, minHeight: 480, maxHeight: .infinity)
        // touch your trackpad while you're here and you get the one you're changing
        .onChange(of: at) { s.onCall = false }
        .onChange(of: at, initial: true) { s.trying = s.bars.contains { $0.id == at } ? at : nil }
    }
}

extension AppBar {
    var title: String { id == AppBar.everywhere.id ? "Default" : name }
}

struct BarIcon: View {
    let bar: AppBar
    let size: Double
    var body: some View {
        if let u = bar.url {
            Image(nsImage: NSWorkspace.shared.icon(forFile: u.path)).resizable().frame(width: size, height: size)
        } else {
            Image(systemName: TrackbarApp.icon).font(.system(size: size * 0.7)).foregroundStyle(.primary).frame(width: size, height: size)
        }
    }
}

// what's running is most likely what you want
private struct AddApp: View {
    let added: (String) -> Void
    private func add(_ id: String, _ name: String) {
        let s = Settings.shared
        if let b = s.bars.first(where: { $0.apps.contains(id) }) { return added(b.id) }
        s.added.append(OwnApp(id: id, name: name))
        added(id)
    }
    var body: some View {
        Menu {
            let have = Set(Settings.shared.bars.flatMap(\.apps) + [Bundle.main.bundleIdentifier ?? ""])
            let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !have.contains($0.bundleIdentifier ?? "") }
            ForEach(running, id: \.processIdentifier) { a in
                Button(a.localizedName ?? "") { if let id = a.bundleIdentifier { add(id, a.localizedName ?? id) } }
            }
            Button("Choose…") {
                let p = NSOpenPanel()
                p.allowedContentTypes = [.application]
                p.directoryURL = URL(filePath: "/Applications")
                guard p.runModal() == .OK, let u = p.url, let id = Bundle(url: u)?.bundleIdentifier else { return }
                add(id, FileManager.default.displayName(atPath: u.path).replacingOccurrences(of: ".app", with: ""))
            }
        } label: { Label("Add App", systemImage: "plus") }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
    }
}

private struct PermissionsPage: View {
    private var p: Permissions { .shared }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("Permissions").font(.system(size: 26, weight: .bold))
                    Spacer()
                    if !p.done { Button("Allow All") { p.allowAll() }.buttonStyle(.borderedProminent).controlSize(.large).disabled(p.busy) }
                }
                PermissionsList()
                if !p.done { Text("macOS asks about each app separately. Closed apps open in the background for a moment.").foregroundStyle(.secondary) }
            }
            .frame(width: 560, alignment: .leading)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
        }
    }
}

private struct GeneralPage: View {
    @Bindable private var s = Settings.shared
    let film: Film, help: () -> Void
    @State private var login = SMAppService.mainApp.status == .enabled

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack(spacing: 20) { look("Touch Bar", false); look("Glass", true) }
                    .padding(.bottom, 8)
                row("Edge") {
                    Picker("Edge", selection: $s.bottom) { Text("Top").tag(false); Text("Bottom").tag(true) }.pickerStyle(.segmented).labelsHidden()
                }
                row("Strip Size", "\(Int((s.strip * 100).rounded()))%") { Slider(value: $s.strip, in: 0.1...0.3).accessibilityLabel("Strip Size") }
                row("Stays Open", stays) { Slider(value: Binding(get: { s.stay }, set: { s.stay = ($0 * 2).rounded() / 2 }), in: Settings.stays).accessibilityLabel("Stays Open") }
                    .help("How long the bar stays up after you let go")
                row("Haptics", s.strength < 0.05 ? "Off" : "\(Int((s.strength * 100).rounded()))%") {
                    Slider(value: $s.strength, in: 0...1) { editing in if !editing { Motor.shared.tick(.notch) } }.accessibilityLabel("Haptics")
                }
                row("Slider Press", s.push < 1 ? "Just rest" : s.push < 66 ? "Light" : s.push < 91 ? "Medium" : "Firm") {
                    Slider(value: Binding(get: { max(s.push, 40) }, set: { s.push = $0 < 45 ? 0 : $0 }), in: 40...120).accessibilityLabel("Slider Press")
                }
                .help("How hard you press for volume, brightness and songs")
                row("Next Key") {
                    HStack(spacing: 14) {
                        Toggle("Next Key", isOn: $s.next).labelsHidden().toggleStyle(.switch)
                        if s.next { Button("Forget Habits") { Do.q.async { Habits.forget() } } }
                    }
                }
                .help("One key that guesses what you want next. It learns on your Mac, and nothing leaves it")
                row("Rewind") {
                    Toggle("Rewind", isOn: $s.rewind).labelsHidden().toggleStyle(.switch)
                }
                .help("Slide back and forth through undo and redo")
                row("Last App") {
                    Toggle("Last App", isOn: $s.last).labelsHidden().toggleStyle(.switch)
                }
                .help("Tap the corner to go back an app. Press it to see everything you've got open")
                row("Settings Button") {
                    Toggle("Settings Button", isOn: $s.gear).labelsHidden().toggleStyle(.switch)
                }
                .help("Opens this window from near the end of the bar")
                row("Film Mode") {
                    Toggle("Film Mode", isOn: Binding(get: { film.on }, set: { film.on = $0 })).labelsHidden().toggleStyle(.switch)
                }
                .help("Clicks you can hear and your finger on screen, for recording. F1 does the same")
                row("Start at Login") {
                    Toggle("Start at Login", isOn: Binding(get: { login }, set: start)).labelsHidden().toggleStyle(.switch)
                }
                HStack(spacing: 12) {
                    Button("How It Works", action: help)
                    Button("Report a Bug") { NSWorkspace.shared.open(URL(string: "https://github.com/bt-vdla/trackbar/issues")!) }
                }
                .padding(.top, 8)
            }
            .frame(width: 520, alignment: .leading)
            .padding(.vertical, 28)
            .frame(maxWidth: .infinity)
        }
    }

    private func start(_ on: Bool) {
        let me = SMAppService.mainApp
        if on { try? me.register() } else { try? me.unregister() }
        login = me.status == .enabled
        if on, me.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }   // you turned it off over there, so that's where it goes back on
    }

    private var stays: String { s.stay == 1 ? "1 second" : "\(s.stay.formatted(.number.precision(.fractionLength(0...1)))) seconds" }

    private func row(_ name: String, _ value: String? = nil, @ViewBuilder _ control: () -> some View) -> some View {
        HStack(spacing: 16) {
            Text(name).frame(width: 110, alignment: .leading)
            control().frame(maxWidth: 290, alignment: .leading)
            if let value { Text(value).monospacedDigit().foregroundStyle(.secondary) }
        }
    }

    private func look(_ name: String, _ glass: Bool) -> some View {
        Button { s.glass = glass } label: {
            VStack(spacing: 10) {
                LookPicture(glass: glass).accessibilityHidden(true)
                    .clipShape(.rect(cornerRadius: 16, style: .continuous))
                    .overlay { if s.glass == glass { RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(.tint, lineWidth: 3).padding(-5) } }
                Text(name).fontWeight(s.glass == glass ? .semibold : .regular)
            }
            .contentShape(.rect)   // the picture lets clicks through, so without this only the word counts
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(s.glass == glass ? .isSelected : [])
    }
}

// the control strip, close up
struct LookPicture: View {
    let glass: Bool
    var size = CGSize(width: 250, height: 104), scale = 0.72
    @State private var m = Model()
    var body: some View {
        let b = AppBar.everywhere.having(next: AppBar.smart, rewind: Settings.shared.rewind, last: Settings.shared.last).geared(Settings.shared.gear), h = BarView.tall(glass), x = AppBar.size.width - AppBar.stripWidth
        ZStack {
            LinearGradient(colors: [Color(0x3A7BD5), Color(0x8E54C9), Color(0xF08A5D)], startPoint: .topLeading, endPoint: .bottomTrailing)
            Keys(m: m, bar: b, frames: b.frames(), from: b.tail, to: b.controls.count)
                .offset(x: -x).frame(width: AppBar.stripWidth, height: h, alignment: .topLeading)
                .padding(BarView.edge)
                .background { if !glass { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.black) } }
                .scaleEffect(scale)
        }
        .environment(\.glass, glass)
        .environment(\.colorScheme, .dark)
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }
}

// one bar. the real thing on top, everything you could add to it below, and you just drag
struct BarPage: View {
    let b: AppBar, stock: AppBar, live: Model
    var call = false                                          // the one for when you're on a call
    var gone: () -> Void = {}
    @State private var draft: [String]?                       // while you're dragging
    @State private var lift: (id: String, at: CGPoint, spare: Bool)?
    @State private var home = CGRect.zero                     // where the bar is on the page
    @State private var tiles: [String: CGRect] = [:]
    @State private var editing: OwnKey?
    @State private var picking: String?                       // the emoji you're changing, or a new one
    @State private var removing = false
    @State private var m = Model()
    @Environment(\.accessibilityReduceMotion) private var calm
    private var s: Settings { .shared }

    private var layout: Layout { s.layouts[b.id] ?? Layout() }
    private var keys: [String] { draft ?? b.controls[..<b.mine].map(\.id) }
    private var shown: AppBar { draft.map { arranged($0) } ?? b }
    private func arranged(_ k: [String]) -> AppBar { stock.arranged(Layout(keys: k, own: layout.own), edit: b.edit) }
    private func fits(_ k: [String]) -> Bool { arranged(k).roomy }
    private var roomForEmoji: Bool {
        let k = OwnKey("🙂")
        return stock.arranged(Layout(keys: keys + [k.id], own: layout.own + [k])).roomy
    }
    private var spare: [Control] {
        let on = Set(keys)
        return stock.pool(layout.own).filter { !on.contains($0.id) || (lift?.spare == true && lift?.id == $0.id) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                header
                if stock.talks {
                    Picker("Bar", selection: Binding(get: { s.onCall }, set: { s.onCall = $0 })) { Text("Normal").tag(false); Text("On a Call").tag(true) }
                        .pickerStyle(.segmented).labelsHidden().fixedSize().frame(maxWidth: .infinity).padding(.top, 22)
                }
                bar.padding(.top, stock.talks ? 20 : 30)
                Text(hint).foregroundStyle(.secondary).padding(.top, 14).frame(maxWidth: .infinity)
                tray.padding(.top, 34)
                Spacer(minLength: 0)
            }
            .padding(EdgeInsets(top: 28, leading: 28, bottom: 28, trailing: 28))
            .frame(width: AppBar.room + 2 * BarView.edge + 56)
            .overlay(alignment: .topLeading) { held }
            .contentShape(.rect)
            .coordinateSpace(.named("page"))
            .simultaneousGesture(drag)
            .frame(maxWidth: .infinity)
        }
        .environment(\.glass, s.glass)
        .onChange(of: b.edit, initial: true) { m.pose(b, Shot.sample.merging(live.last(b)) { $1 }, x: 0, hover: nil, grabbed: nil) }
        .popover(item: $editing) { k in
            KeyEditor(key: k, isNew: !layout.own.contains { $0.id == k.id }, save: save, delete: delete)
        }
        .confirmationDialog("Remove the \(b.title) bar?", isPresented: $removing) {
            Button("Remove", role: .destructive) { gone(); s.layouts[b.id] = nil; s.off.remove(b.id); s.added.removeAll { $0.id == b.id } }
        } message: { Text("\(b.title) goes back to the default bar.") }
    }

    private var hint: String {
        if s.off.contains(b.id) { return "This bar's off." }
        return keys.isEmpty ? "Drag some keys up here." : (shown.controls[..<shown.mine].contains(where: \.isEmoji) ? "Click an emoji to change it. " : "") + "Drag keys to move them, or off the bar to remove them."
    }

    private var header: some View {
        HStack(spacing: 14) {
            BarIcon(bar: b, size: 44)
            Text(b.title).font(.system(size: 26, weight: .bold))
            Spacer()
            if layout[call: call] != nil { Button("Reset") { change { $0[call: call] = nil } } }
            if s.added.contains(where: { $0.id == b.id }) { Button("Remove") { removing = true } }
            Toggle(b.title, isOn: Binding(get: { !s.off.contains(b.id) }, set: { if $0 { s.off.remove(b.id) } else { s.off.insert(b.id) } }))
                .labelsHidden().toggleStyle(.switch)
        }
    }

    // the app's side of it, full size
    private var bar: some View {
        let a = shown, h = BarView.tall(s.glass), f = a.frames()
        return Keys(m: m, bar: a, frames: f, from: 0, to: a.mine, hidden: lift?.id)
            .frame(width: AppBar.room, height: h, alignment: .topLeading)
            .clipped()
            .modifier(Dark(on: !s.glass))
            .accessibilityHidden(true)   // the handles say it
            .overlay(alignment: .topLeading) {
                ForEach(Array(zip(0..<a.mine, a.controls[..<a.mine])), id: \.1.id) { i, c in
                    if let f = f[i] { handle(c, i).frame(width: f.width, height: h).offset(x: f.x) }
                }
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("page")) } action: { home = $0 }
            .padding(BarView.edge)
            .background { if !s.glass { RoundedRectangle(cornerRadius: 11, style: .continuous).fill(.black) } }
            .animation(calm ? nil : .spring(duration: 0.28, bounce: 0.12), value: keys)
            .saturation(s.off.contains(b.id) ? 0 : 1)
            .opacity(s.off.contains(b.id) ? 0.4 : 1)
    }

    // sits on top of a key. dragging's up to the page, this is everything else
    private func handle(_ c: Control, _ i: Int) -> some View {
        Color.clear.contentShape(.rect)
            .help(c.name)
            .onTapGesture { change(c) }
            .contextMenu { actions(c, i) }
            .popover(isPresented: picks(c.id), arrowEdge: .bottom) { EmojiPicker { swap(c.id, $0) } }
            .accessibilityElement()
            .accessibilityLabel(c.name)
            .accessibilityActions { actions(c, i) }
    }
    @ViewBuilder private func actions(_ c: Control, _ i: Int) -> some View {
        if c.isEmoji || c.own != nil { Button(c.isEmoji ? "Change Emoji…" : "Edit…") { change(c) } }
        if i > 0 { Button("Move Left") { move(c.id, to: i - 1) } }
        if i + 1 < keys.count { Button("Move Right") { move(c.id, to: i + 1) } }
        Button("Remove") { change { $0[call: call] = keys.filter { $0 != c.id } } }
    }
    private func change(_ c: Control) {
        if let k = layout.own.first(where: { $0.id == c.id && $0.emoji == nil }) { editing = k } else if c.isEmoji { picking = c.id }
    }
    private func picks(_ id: String) -> Binding<Bool> { Binding(get: { picking == id }, set: { if !$0, picking == id { picking = nil } }) }
    // the new one goes right where the old one was
    private func swap(_ id: String?, _ e: Character) {
        let k = OwnKey(e), with = id.map { id in keys.map { $0 == id ? k.id : $0 } } ?? keys + [k.id]
        picking = nil
        change { $0.own.append(k); $0[call: call] = with }
    }
    private func move(_ id: String, to i: Int) {
        var k = keys.filter { $0 != id }
        k.insert(id, at: i)
        change { $0[call: call] = k }
    }

    private var tray: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 7), spacing: 22) {
            ForEach(spare) { c in
                let ok = lift != nil || fits(keys + [c.id])
                Button { if lift == nil, ok { change { $0[call: call] = keys + [c.id] } } } label: { tile(c.name) { Cap(m: m, c: c).accessibilityHidden(true) } }
                    .buttonStyle(.plain)
                    .disabled(!ok)
                    .opacity(lift?.id == c.id ? 0 : ok ? 1 : 0.35)
                    .help(ok ? layout.own.first { $0.id == c.id }?.shows ?? c.name : "There's no room for this one. Take something off first")
                    .contextMenu { if let k = layout.own.first(where: { $0.id == c.id }) { Button("Edit…") { editing = k } } }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .named("page")) } action: { tiles[c.id] = $0 }
            }
            Button { editing = OwnKey() } label: {
                tile("New Shortcut") { Image(systemName: "plus").font(.system(size: 17, weight: .medium)).foregroundStyle(.tint).frame(width: 60, height: BarView.tall(s.glass)) }
            }
            .buttonStyle(.plain)
            let room = roomForEmoji
            Button { picking = "" } label: {
                tile("New Emoji") { Image(systemName: "face.smiling").font(.system(size: 17, weight: .medium)).foregroundStyle(.tint).frame(width: 60, height: BarView.tall(s.glass)) }
            }
            .buttonStyle(.plain)
            .disabled(!room).opacity(room ? 1 : 0.35)
            .help(room ? "New Emoji" : "There's no room for this one. Take something off first")
            .popover(isPresented: picks(""), arrowEdge: .bottom) { EmojiPicker { swap(nil, $0) } }
        }
        .animation(calm ? nil : .spring(duration: 0.28, bounce: 0.1), value: spare.map(\.id))
    }
    private func tile(_ name: String, @ViewBuilder _ cap: () -> some View) -> some View {
        VStack(spacing: 8) { cap(); Text(name).font(.system(size: 11)).lineLimit(1) }.frame(maxWidth: .infinity).contentShape(.rect)
    }

    // --- dragging. the page does it, since the key you've got keeps moving between the bar and the tray ---
    private var drag: some Gesture {
        DragGesture(minimumDistance: 4, coordinateSpace: .named("page"))
            .onChanged { g in
                if lift == nil {
                    guard let (id, spare) = hit(g.startLocation) else { return }
                    lift = (id, g.location, spare)
                }
                lift?.at = g.location
                if let id = lift?.id { let k = placed(id, g.location); if k != keys { draft = k } }
            }
            .onEnded { _ in
                guard lift != nil else { return }
                if let draft, draft != b.controls[..<b.mine].map(\.id) { change { $0[call: call] = draft } }
                draft = nil
                // the click that ends a drag isn't a click on whatever's under it
                DispatchQueue.main.async { lift = nil }
            }
    }
    private func hit(_ p: CGPoint) -> (String, Bool)? {
        let f = b.frames()
        if home.contains(p), let i = (0..<b.mine).first(where: { i in f[i].map { p.x - home.minX >= $0.x && p.x - home.minX <= $0.x + $0.width } ?? false }) { return (b.controls[i].id, false) }
        let on = Set(keys)
        return tiles.first { $0.value.contains(p) && !on.contains($0.key) && spare.map(\.id).contains($0.key) }.map { ($0.key, true) }
    }
    private func placed(_ id: String, _ p: CGPoint) -> [String] {
        var k = keys.filter { $0 != id }
        guard home.insetBy(dx: -40, dy: -34).contains(p) else { return k }
        let a = arranged(k), f = a.frames()[..<a.mine].compactMap { $0 }
        let with = k.count
        k.insert(id, at: min(f.filter { $0.x + $0.width / 2 < p.x - home.minX }.count, with))
        // it was already on there, so there's room
        return fits(k) || b.controls[..<b.mine].contains { $0.id == id } ? k : k.filter { $0 != id }
    }
    @ViewBuilder private var held: some View {
        if let lift, let c = stock.pool(layout.own).first(where: { $0.id == lift.id }) {
            Cap(m: m, c: c).scaleEffect(1.15).shadow(color: .black.opacity(0.3), radius: 8, y: 4).position(lift.at).allowsHitTesting(false)
        }
    }

    // --- saving ---
    private func change(_ f: (inout Layout) -> Void) {
        var l = layout
        f(&l)
        let on = (l.keys ?? []) + (l.call ?? [])
        l.own.removeAll { $0.emoji != nil && !on.contains($0.id) }   // easy to pick again, so don't keep them around
        s.layouts[b.id] = l == Layout() ? nil : l
    }
    private func save(_ k: OwnKey) {
        let isNew = !layout.own.contains { $0.id == k.id }
        change { l in
            if let i = l.own.firstIndex(where: { $0.id == k.id }) { l.own[i] = k; return }
            l.own.append(k)
        }
        // straight onto the bar if there's room
        if isNew, fits(keys + [k.id]) { let with = keys + [k.id]; change { $0[call: call] = with } }
        editing = nil
    }
    private func delete(_ k: OwnKey) {
        change { l in l.own.removeAll { $0.id == k.id }; l.keys?.removeAll { $0 == k.id }; l.call?.removeAll { $0 == k.id } }
        editing = nil
    }
}

private struct Dark: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View { if on { content.environment(\.colorScheme, .dark) } else { content } }
}

// a key by itself. the wide ones fold down to their icon
struct Cap: View {
    let m: Model
    let c: Control
    @Environment(\.glass) private var glass
    var body: some View {
        let w = c.word == nil ? 60 : min(c.width, 92), h = BarView.tall(glass)
        KeyView(m: m, c: c.with { $0.kind = .button; $0.read = nil }, width: w, first: true, last: true, open: false, held: false, on: false)
            .frame(width: w, height: h)
            .background { if glass { Color.clear.modifier(Pane(fill: c.fill)) } }
            .modifier(Dark(on: !glass))
    }
}

// one click and it's on the bar. anything that isn't here is in macOS's own list
private struct EmojiPicker: View {
    let pick: (Character) -> Void
    @State private var typed = ""
    @FocusState private var typing: Bool
    private static let usual = Array("😂🤣😊🥰😍😘😎🤩🥳😅🙂🙃😉😌🤔😏🤯😱😭🥲🥺😢😡🙄😴👍👎👏🙌🙏💪🤝👋🤞👀🧠🫶❤️🧡💙💜💔🔥✨🎉💯✅❌⚡️🚀🎂☕️🍕🏆💀👻")

    var body: some View {
        VStack(spacing: 14) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(38), spacing: 2), count: 8), spacing: 2) {
                ForEach(EmojiPicker.usual, id: \.self) { e in EmojiKey(e: e) { pick(e) } }
            }
            HStack(spacing: 10) {
                // macOS's list types into whatever's focused, so it needs somewhere to type
                TextField("Type or paste one", text: $typed).textFieldStyle(.roundedBorder).focused($typing)
                    .onChange(of: typed) { if let e = typed.last(where: \.isEmoji) { pick(e) } }
                Button("All Emoji") { typing = true; DispatchQueue.main.async { NSApp.orderFrontCharacterPalette(nil) } }
            }
        }
        .padding(16)
    }
}
private struct EmojiKey: View {
    let e: Character
    let tap: () -> Void
    @State private var over = false
    var body: some View {
        Button(action: tap) { Text(String(e)).font(.system(size: 24)).frame(width: 38, height: 36).background(over ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 8, style: .continuous)).contentShape(.rect) }
            .buttonStyle(.plain)
            .onHover { over = $0 }
            .accessibilityLabel(e.emojiName)
    }
}

// name it, press it, pick a picture
private struct KeyEditor: View {
    @State var key: OwnKey
    let isNew: Bool
    let save: (OwnKey) -> Void, delete: (OwnKey) -> Void
    private static let icons = ["star", "bolt", "heart", "flag", "bookmark", "tag", "paperplane", "tray", "folder", "doc", "pencil", "scissors", "link", "photo", "camera", "play", "stop", "mic", "video", "phone",
                                "message", "envelope", "calendar", "clock", "bell", "eye", "lock", "globe", "terminal", "hammer", "ladybug", "sparkles", "wand.and.sparkles", "arrow.clockwise", "plus"]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Recorder(key: $key)
            TextField("Name", text: $key.name).textFieldStyle(.roundedBorder)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(30), spacing: 4), count: 9), spacing: 4) {
                ForEach([""] + KeyEditor.icons, id: \.self) { i in
                    Button { key.icon = key.icon == i ? "" : i } label: {
                        Group { if i.isEmpty { Text("Aa").font(.system(size: 13)) } else { Image(systemName: i).font(.system(size: 14)) } }
                            .frame(width: 30, height: 28)
                            .foregroundStyle(key.icon == i ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                            .background(key.icon == i ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 7, style: .continuous))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(i.isEmpty ? "Show the name" : i)
                }
            }
            HStack {
                if !isNew { Button("Delete", role: .destructive) { delete(key) } }
                Spacer()
                Button(isNew ? "Add" : "Save") {
                    key.name = key.name.trimmingCharacters(in: .whitespaces)
                    if key.name.isEmpty { key.name = key.shows }
                    save(key)
                }
                .buttonStyle(.borderedProminent).disabled(key.shows.isEmpty)
            }
        }
        .padding(18)
        .frame(width: 340)
    }
}

private struct Recorder: View {
    @Binding var key: OwnKey
    @State private var watching: Any?
    @State private var quiet: UnsafeMutableRawPointer?
    var body: some View {
        Button { if watching == nil { listen() } else { stop() } } label: {
            Text(watching != nil ? "Press the keys…" : key.shows.isEmpty ? "Record Shortcut" : key.shows).font(.system(size: 17, weight: .medium)).frame(maxWidth: .infinity)
        }
        .controlSize(.extraLarge)
        .onAppear { if key.shows.isEmpty { listen() } }
        .onDisappear(perform: stop)
    }
    private func listen() {
        quiet = PushSymbolicHotKeyMode(OptionBits(kHIHotKeyModeAllDisabled))   // or ⌘Space would just open spotlight
        watching = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { e in
            if e.type == .leftMouseDown {
                // going to type a name. that's not the shortcut
                let v = e.window?.contentView?.hitTest(e.locationInWindow)
                if v is NSTextField || v is NSText { stop() }
                return e
            }
            let mods = e.modifierFlags.intersection([.command, .shift, .option, .control])
            key.code = e.keyCode
            key.flags = UInt64(mods.rawValue)   // same bits either way
            key.shows = Recorder.name(e.keyCode, mods, e.charactersIgnoringModifiers ?? "")
            stop()
            return nil
        }
    }
    private func stop() {
        if let watching { NSEvent.removeMonitor(watching) }
        if let quiet { PopSymbolicHotKeyMode(quiet) }
        watching = nil; quiet = nil
    }

    static func name(_ code: UInt16, _ mods: NSEvent.ModifierFlags, _ typed: String) -> String {
        let special: [UInt16: String] = [36: "↩", 48: "⇥", 49: "Space", 51: "⌫", 53: "esc", 76: "⌅", 115: "↖", 116: "⇞", 117: "⌦", 119: "↘", 121: "⇟", 123: "←", 124: "→", 125: "↓", 126: "↑",
                                         122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9", 109: "F10", 103: "F11", 111: "F12"]
        let m = [(NSEvent.ModifierFlags.control, "⌃"), (.option, "⌥"), (.shift, "⇧"), (.command, "⌘")].filter { mods.contains($0.0) }.map(\.1).joined()
        return m + (special[code] ?? typed.uppercased())
    }
}
