import SwiftUI

// the only real window. shows up when something's in the way
struct SetupView: View {
    enum Need { case trackpad, access }
    let need: Need

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: need == .access ? "hand.point.up.left.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 40, weight: .medium)).foregroundStyle(.tint).frame(height: 52)
            Text(need == .access ? "One switch and you're in" : "Can't read the trackpad")
                .font(.title2.bold())
            Text(need == .access
                 ? "Trackbar needs Accessibility so the cursor stays still while you use the top strip. Turn on Trackbar in the list and this closes by itself."
                 : "Trackbar needs the built-in trackpad on a MacBook, or a Magic Trackpad. If you've got one connected, quit and open Trackbar again.")
                .multilineTextAlignment(.center).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Group {
                if need == .access {
                    Button("Open Settings") { NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!) }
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
