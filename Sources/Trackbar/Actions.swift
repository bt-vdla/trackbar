import AppKit
import CoreAudio

// the real actions. everything here runs on one background queue so the bar never waits on an app
enum Do {
    static let q = DispatchQueue(label: "actions", qos: .userInitiated)

    // --- keys ---
    static func key(_ code: CGKeyCode, _ flags: CGEventFlags = []) {
        let src = CGEventSource(stateID: .privateState)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: code, keyDown: down)
            e?.flags = flags
            e?.post(tap: .cghidEventTap)
        }
    }

    // the play / next / previous keys on the keyboard
    enum Media: Int { case play = 16, next = 17, previous = 18 }
    static func media(_ m: Media) {
        for (state, flags) in [(0xA, 0xA00), (0xB, 0xB00)] {
            NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: .init(rawValue: UInt(flags)), timestamp: 0, windowNumber: 0,
                               context: nil, subtype: 8, data1: m.rawValue << 16 | state << 8, data2: -1)?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    static func missionControl() {
        DispatchQueue.main.async { NSWorkspace.shared.open(URL(fileURLWithPath: "/System/Applications/Mission Control.app")) }
    }

    // --- volume ---
    private static func output() -> AudioDeviceID {
        var id = AudioDeviceID(0), n = UInt32(MemoryLayout<AudioDeviceID>.size)
        var a = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice, mScope: kAudioObjectPropertyScopeGlobal, mElement: 0)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &a, 0, nil, &n, &id)
        return id
    }
    private static let mainVolume: AudioObjectPropertySelector = 0x766D_7663   // 'vmvc', what the volume keys move
    private static func address(_ s: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: s, mScope: kAudioDevicePropertyScopeOutput, mElement: 0)
    }
    static var volume: Double {
        get {
            var v = Float32(0), n = UInt32(4), a = address(mainVolume)
            AudioObjectGetPropertyData(output(), &a, 0, nil, &n, &v)
            return Double(v)
        }
        set {
            var v = Float32(newValue), a = address(mainVolume)
            AudioObjectSetPropertyData(output(), &a, 0, nil, 4, &v)
            if newValue > 0, muted { muted = false }
        }
    }
    static var muted: Bool {
        get {
            var v = UInt32(0), n = UInt32(4), a = address(kAudioDevicePropertyMute)
            AudioObjectGetPropertyData(output(), &a, 0, nil, &n, &v)
            return v != 0
        }
        set {
            var v = UInt32(newValue ? 1 : 0), a = address(kAudioDevicePropertyMute)
            AudioObjectSetPropertyData(output(), &a, 0, nil, 4, &v)
        }
    }

    // --- brightness, same private call the keys use ---
    private static let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    private static func builtIn() -> CGDirectDisplayID {
        var ids = [CGDirectDisplayID](repeating: 0, count: 8), n = UInt32(0)
        CGGetOnlineDisplayList(8, &ids, &n)
        return ids.prefix(Int(n)).first { CGDisplayIsBuiltin($0) != 0 } ?? CGMainDisplayID()
    }
    static var brightness: Double {
        get {
            guard let p = dlsym(ds, "DisplayServicesGetBrightness") else { return 0 }
            var v = Float(0)
            _ = unsafeBitCast(p, to: (@convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32).self)(builtIn(), &v)
            return Double(v)
        }
        set {
            guard let p = dlsym(ds, "DisplayServicesSetBrightness") else { return }
            _ = unsafeBitCast(p, to: (@convention(c) (UInt32, Float) -> Int32).self)(builtIn(), Float(newValue))
        }
    }

    // --- applescript. macOS asks once per app ---
    private static var compiled: [String: NSAppleScript] = [:]
    static func script(_ src: String, keep: Bool = false) -> (NSAppleEventDescriptor?, denied: Bool) {
        let s = compiled[src] ?? NSAppleScript(source: src)
        if keep { compiled[src] = s }
        var err: NSDictionary?
        let r = s?.executeAndReturnError(&err)
        return (err == nil ? r : nil, err?[NSAppleScript.errorNumber] as? Int == -1743)
    }
    static let needsOK = "Allow in Settings › Automation"
}
