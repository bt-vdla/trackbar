import SwiftUI

// the only real window. shows up when something's in the way
struct SetupView: View {
    enum Need { case trackpad, access, move }
    let need: Need

    static func openAccess() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    private var words: (icon: String, title: String, body: String) {
        switch need {
        case .access: ("hand.point.up.left.fill", "One switch and you're in",
                       "Trackbar needs Accessibility so the cursor stays still while you use the strip. Turn on Trackbar in the list and this closes by itself.\n\nAlready on? That's from an older version. Remove it with the minus button, then open Trackbar again.")
        case .trackpad: ("exclamationmark.triangle.fill", "Can't read the trackpad",
                         "Trackbar needs the built-in trackpad on a MacBook, or a Magic Trackpad. If you've got one connected, quit and open Trackbar again.")
        case .move: ("folder.fill", "Move it to Applications first",
                     "Drag Trackbar into your Applications folder, then open it from there. Otherwise macOS forgets the permission it needs.")
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: words.icon).font(.system(size: 40, weight: .medium)).foregroundStyle(.tint).frame(height: 52)
            Text(words.title).font(.title2.bold())
            Text(words.body).multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Group {
                if need == .access {
                    Button("Open Settings") { SetupView.openAccess() }
                } else {
                    Button("Quit Trackbar") { NSApp.terminate(nil) }
                }
            }
            .buttonStyle(.glassProminent).controlSize(.large).padding(.top, 6)
        }
        .padding(32)
        .frame(width: 380)
    }
}
