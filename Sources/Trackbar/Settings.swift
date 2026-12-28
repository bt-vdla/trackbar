import SwiftUI

@Observable final class Settings {
    static let shared = Settings()
    @ObservationIgnored private let d = UserDefaults.standard

    var strip: Double { didSet { d.set(strip, forKey: "strip"); apply() } }         // share of the pad
    var bottom: Bool { didSet { d.set(bottom, forKey: "bottom"); apply() } }          // which edge
    var strength: Double { didSet { d.set(strength, forKey: "strength"); apply() } }
    var off: Set<String> { didSet { d.set(Array(off), forKey: "off"); changed() } }
    var welcomed: Bool { didSet { d.set(welcomed, forKey: "welcomed") } }
    var ready = false          // Accessibility is on and the strip is live
    @ObservationIgnored var changed: () -> Void = {}

    private init() {
        d.register(defaults: ["strip": 0.18, "strength": 0.7])
        strip = d.double(forKey: "strip")
        strength = d.double(forKey: "strength")
        bottom = d.bool(forKey: "bottom")
        welcomed = d.bool(forKey: "welcomed")
        off = Set(d.stringArray(forKey: "off") ?? [])
    }

    func apply() {
        Motor.shared.strength = Float(strength)
        let edge = Float(1 - strip)
        Trackpad.shared.lock.with { Trackpad.shared.strip.edge = edge; Trackpad.shared.strip.bottom = bottom }
        changed()
    }
}

// the little menu bar popover
struct SettingsView: View {
    @Bindable var s = Settings.shared
    let film: Film
    var help: () -> Void = {}
    var seen: () -> Void = {}

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !s.ready {
                Button { SetupView.openAccess() } label: { Label("Turn On Accessibility", systemImage: "exclamationmark.triangle.fill").frame(maxWidth: .infinity) }
                    .buttonStyle(.borderedProminent)
            }
            Picker("Edge", selection: $s.bottom) {
                Text("Top").tag(false)
                Text("Bottom").tag(true)
            }
            .pickerStyle(.segmented)
            row("Strip Size", "\(Int((s.strip * 100).rounded()))%") {
                Slider(value: $s.strip, in: 0.1...0.3)
            }
            row("Haptics", s.strength < 0.05 ? "Off" : "\(Int((s.strength * 100).rounded()))%") {
                Slider(value: $s.strength, in: 0...1) { editing in if !editing { Motor.shared.tick(.notch) } }
            }
            Divider()
            VStack(spacing: 8) {
                ForEach(AppBar.all) { b in
                    toggle(b.name, Binding(get: { !s.off.contains(b.id) }, set: { if $0 { s.off.remove(b.id) } else { s.off.insert(b.id) } }))
                }
            }
            Divider()
            toggle("Film Mode (F1)", Binding(get: { film.on }, set: { film.on = $0 }))
            Button("How It Works", action: help).buttonStyle(.plain)
            Link("Report a Bug", destination: URL(string: "https://github.com/nithinaru/trackbar/issues")!).foregroundStyle(.primary)
            Button("Quit Trackbar") { NSApp.terminate(nil) }.keyboardShortcut("q").buttonStyle(.plain).foregroundStyle(.secondary)
        }
        .padding(16)
        .frame(width: 250)
        .onAppear(perform: seen)
    }

    private func row(_ name: String, _ value: String, @ViewBuilder _ slider: () -> some View) -> some View {
        VStack(spacing: 4) {
            HStack { Text(name); Spacer(); Text(value).foregroundStyle(.secondary).monospacedDigit() }
            slider().controlSize(.small).accessibilityLabel(name)
        }
    }

    private func toggle(_ name: String, _ on: Binding<Bool>) -> some View {
        HStack { Text(name); Spacer(); Toggle(name, isOn: on).labelsHidden().toggleStyle(.switch).controlSize(.mini) }
    }
}
