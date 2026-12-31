import AppKit

// apple's private multitouch framework, loaded by hand
enum MT {
    typealias Ref = UnsafeMutableRawPointer
    typealias Frame = @convention(c) (Ref?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
    private static let lib = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW)

    static func sym<T>(_ name: String, _: T.Type) -> T? {
        guard let lib, let p = dlsym(lib, name) else { return nil }
        return unsafeBitCast(p, to: T.self)
    }
}

func now() -> Double { ProcessInfo.processInfo.systemUptime }

// touches come in ~121 times a sec on the framework's own thread. only strip ones reach the ui
final class Trackpad {
    static let shared = Trackpad()
    let lock = Lock()
    var strip = Strip()                          // behind the lock
    var onEvent: ((Strip.Event, Double, _ force: Double?) -> Void)?   // called on main
    private(set) var id: UInt64 = 0
    private var dev: MT.Ref?

    func open() -> Bool {
        guard let create = MT.sym("MTDeviceCreateDefault", (@convention(c) () -> MT.Ref?).self),
              let register = MT.sym("MTRegisterContactFrameCallback", (@convention(c) (MT.Ref, MT.Frame) -> Void).self),
              let getID = MT.sym("MTDeviceGetDeviceID", (@convention(c) (MT.Ref, UnsafeMutablePointer<UInt64>) -> Int32).self),
              let d = create() else { return false }
        dev = d
        _ = getID(d, &id)
        register(d) { _, data, n, _, _ in
            Trackpad.shared.frame(data, Int(n))
            return 0
        }
        guard start() else { return false }
        // it goes quiet after sleep, so kick it
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.stop(); _ = self?.start() }
        }
        return true
    }

    private func start() -> Bool {
        guard let dev, let f = MT.sym("MTDeviceStart", (@convention(c) (MT.Ref, Int32) -> Int32).self) else { return false }
        return f(dev, 0) == 0
    }

    private func stop() {
        guard let dev, let f = MT.sym("MTDeviceStop", (@convention(c) (MT.Ref) -> Int32).self) else { return }
        _ = f(dev)
    }

    private func frame(_ data: UnsafeMutableRawPointer?, _ n: Int) {
        let t = now()
        let fingers = data.map { Array(UnsafeBufferPointer(start: $0.assumingMemoryBound(to: Finger.self), count: n)) } ?? []
        let typing = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 0.3
        let (event, force) = lock.with { (strip.frame(fingers, at: t, typing: typing), strip.feels ? strip.force : nil) }
        guard let e = event else { return }
        DispatchQueue.main.async { self.onEvent?(e, t, force) }
    }
}
