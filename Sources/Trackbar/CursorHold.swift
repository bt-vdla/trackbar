import AppKit

// keeps the cursor still while the strip has a finger, by eating trackpad events before anyone sees them.
// needs Accessibility
final class CursorHold {
    static let shared = CursorHold()
    var onPress: (() -> Void)?      // a real press down in the strip. called on main
    var onLost: (() -> Void)?       // Accessibility got switched off
    private var tap: CFMachPort?
    private var eaten: Set<Int64> = []   // buttons whose down we ate. tap thread only
    var running: Bool { tap != nil }

    func start() -> Bool {
        guard tap == nil else { return true }
        let types: [CGEventType] = [.mouseMoved, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .rightMouseDown, .rightMouseUp,
                                    .rightMouseDragged, .otherMouseDown, .otherMouseUp, .otherMouseDragged, .scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | 1 << $1.rawValue }
        guard let p = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask,
                                        callback: { _, type, e, _ in CursorHold.shared.eats(type, e) ? nil : Unmanaged.passUnretained(e) },
                                        userInfo: nil) else { return false }
        tap = p
        let th = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), CFMachPortCreateRunLoopSource(nil, p, 0), .commonModes)
            CGEvent.tapEnable(tap: p, enable: true)
            CFRunLoopRun()
        }
        th.qualityOfService = .userInteractive
        th.start()
        return true
    }

    func stop() {
        guard let p = tap else { return }
        tap = nil
        CGEvent.tapEnable(tap: p, enable: false)
        CFMachPortInvalidate(p)   // its thread runs out of things to do and ends
        onLost?()
    }

    private func eats(_ type: CGEventType, _ e: CGEvent) -> Bool {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            // turning it back on after you've switched us off in Settings would freeze your clicks, so don't
            if AXIsProcessTrusted() { if let tap { CGEvent.tapEnable(tap: tap, enable: true) } } else { DispatchQueue.main.async { self.stop() } }
            return false
        }
        let pad = Trackpad.shared, t = now()
        let button = e.getIntegerValueField(.mouseEventButtonNumber)
        let fromPad = e.getIntegerValueField(.mouseEventSubtype) == 3   // a plugged in mouse is 0, leave it alone
        switch type {
        case .mouseMoved:
            if fromPad, pad.lock.with({ pad.strip.holdsMoves(t) }) { return true }
            if Cursor.hidden { DispatchQueue.main.async { Cursor.hide(false) } }   // you're mousing again
            return false
        case .leftMouseDown, .rightMouseDown, .otherMouseDown:
            guard fromPad, pad.lock.with({ pad.strip.holdsClicks(t) }) else { return false }
            eaten.insert(button)
            DispatchQueue.main.async { self.onPress?() }
            return true
        // an up or drag goes wherever its down went, so nothing gets stuck pressed
        case .leftMouseUp, .rightMouseUp, .otherMouseUp: return eaten.remove(button) != nil
        case .leftMouseDragged, .rightMouseDragged, .otherMouseDragged: return eaten.contains(button)
        case .scrollWheel:
            return e.getIntegerValueField(.scrollWheelEventIsContinuous) == 1 && pad.lock.with { pad.strip.holdsClicks(t) }
        default: return false
        }
    }
}
