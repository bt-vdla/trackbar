import SwiftUI

// floats over everything, never takes focus or clicks, and it's gone completely when hidden
final class Panel: NSPanel {
    private var going: DispatchWorkItem?
    private let top: Bool

    init(_ view: some View, size: CGSize, top: Bool = false) {
        self.top = top
        super.init(contentRect: CGRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        contentView = NSHostingView(rootView: view)
    }
    override var canBecomeKey: Bool { false }

    // macOS draws flat frosted glass in windows without focus. say we look active so it bends light properly.
    // it's only the look, the keyboard stays with your app
    @objc(_hasActiveAppearance) func looksActive() -> Bool { true }
    @objc(_hasKeyAppearance) func looksKey() -> Bool { true }

    func present(_ on: Bool) {
        going?.cancel()
        if on {
            // whichever screen you're working on, just above the dock
            let mouse = NSEvent.mouseLocation
            guard let s = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? .main else { return }
            let v = s.visibleFrame
            setFrameOrigin(CGPoint(x: s.frame.midX - frame.width / 2, y: top ? v.maxY - frame.height - 12 : v.minY))
            orderFrontRegardless()
            // started behind the lock screen, it can get stuck on one desktop. asking again unsticks it
            if !isOnActiveSpace {
                let all = collectionBehavior
                collectionBehavior = []
                collectionBehavior = all
                orderFrontRegardless()
            }
        } else {
            let w = DispatchWorkItem { [weak self] in self?.orderOut(nil) }
            going = w
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: w)   // let the fade finish
        }
    }
}
