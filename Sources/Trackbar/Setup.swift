import SwiftUI

// the only real window. shows up when something's in the way
struct SetupView: View {
    enum Need { case trackpad, move }
    let need: Need

    private var words: (icon: String, title: String, body: String) {
        switch need {
        case .trackpad: ("exclamationmark.triangle.fill", "Can't read the trackpad",
                         "Trackbar needs the built-in trackpad on a MacBook, or a Magic Trackpad. Connect one and this closes by itself.")
        case .move: ("folder.fill", "Move it to Applications first",
                     "Drag Trackbar into your Applications folder, then open it from there. Otherwise macOS forgets the permission it needs.")
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: words.icon).font(.system(size: 40, weight: .medium)).foregroundStyle(.tint).frame(height: 52)
            Text(words.title).font(.title2.bold())
            Text(words.body).multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button("Quit Trackbar") { NSApp.terminate(nil) }
            .buttonStyle(.glassProminent).controlSize(.large).padding(.top, 6)
        }
        .padding(32)
        .frame(width: 380)
    }
}
