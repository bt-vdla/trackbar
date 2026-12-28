import AppKit

// hides the cursor while you're on the strip, like it does when you type. macOS brings it back by itself if we ever quit
enum Cursor {
    private(set) static var hidden = false
    // background apps can't normally hide it. this private flag lets us
    private static let allowed: Bool = {
        typealias Conn = @convention(c) () -> Int32
        typealias SetProp = @convention(c) (Int32, Int32, CFString, CFTypeRef) -> Int32
        let all = UnsafeMutableRawPointer(bitPattern: -2)
        guard let c = dlsym(all, "CGSMainConnectionID"), let s = dlsym(all, "CGSSetConnectionProperty") else { return false }
        let id = unsafeBitCast(c, to: Conn.self)()
        return unsafeBitCast(s, to: SetProp.self)(id, id, "SetsCursorInBackground" as CFString, kCFBooleanTrue) == 0
    }()

    static func hide(_ on: Bool) {
        guard on != hidden, allowed else { return }
        hidden = on
        if on { CGDisplayHideCursor(CGMainDisplayID()) } else { CGDisplayShowCursor(CGMainDisplayID()) }
    }
}
