import AppKit
import Carbon.HIToolbox
import CoreAudio

// macOS's own list of which shortcuts go where on which keyboard
@objc private protocol TIShortcut {
    @objc(shortcutWithKeyEquivalent:modifierFlags:) func make(_ key: String, _ flags: UInt) -> NSObject?
    @objc(localizedKeyboardShortcut:forKeyboardLayout:) func localized(_ s: NSObject, _ layout: String) -> NSObject?
}

// the real actions. everything here runs in the background so the bar never waits on an app
enum Do {
    static let q = DispatchQueue(label: "actions", qos: .userInitiated)
    static let strip = DispatchQueue(label: "strip", qos: .userInitiated)   // volume and such never talk to an app, so they never wait for one

    // --- keys ---
    // shortcuts go by the letter, and letters move around between keyboards. so press whichever key types it on yours
    static func key(_ c: Character, _ flags: CGEventFlags = []) {
        let cmd = flags.contains(.maskCommand), mine = lock.with { keys[cmd] ?? [:] }
        if let k = mine[c] {
            // numbers work without shift everywhere, and with it ⌘3 is a screenshot
            return key(k.code, k.shift && !c.isNumber ? flags.union(.maskShift) : flags)
        }
        // ⌘ and the wrong key could be quit, so only guess if we know nothing about yours
        if let code = us[c], !cmd || mine.isEmpty { key(code, flags) }
    }
    typealias Keys = [Character: (code: CGKeyCode, shift: Bool)]
    private static var keys: [Bool: Keys] = [:]   // true = while cmd's down, some layouts change
    private static let lock = Lock()
    // where the letters are if we couldn't find out, or yours has other letters altogether
    static let us: [Character: CGKeyCode] = ["a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14, "r": 15, "y": 16, "t": 17,
                                             "o": 31, "u": 32, "i": 34, "p": 35, "l": 37, "j": 38, "k": 40, "n": 45, "m": 46, "1": 18, "2": 19, "3": 20, "4": 21, "5": 23,
                                             "=": 24, "-": 27, "]": 30, "[": 33, "'": 39, ";": 41, "\\": 42, ",": 43, "/": 44, ".": 47]
    // main thread, macOS insists
    static func learnKeys() {
        guard let s = TISCopyCurrentKeyboardLayoutInputSource()?.takeRetainedValue() else { return }
        let k = [false: layout(s, cmd: false), true: layout(s, cmd: true)]
        lock.with { keys = k }
    }
    static func layout(_ s: TISInputSource, cmd: Bool) -> Keys {
        guard let p = TISGetInputSourceProperty(s, kTISPropertyUnicodeKeyLayoutData) else { return [:] }
        let data = Unmanaged<CFData>.fromOpaque(p).takeUnretainedValue() as Data
        var k: Keys = [:]
        data.withUnsafeBytes { raw in
            guard let l = raw.baseAddress?.assumingMemoryBound(to: UCKeyboardLayout.self) else { return }
            for shift in [false, true] {
                for code in UInt16(0)...50 {
                    var dead = UInt32(0), n = 0, out = [UniChar](repeating: 0, count: 4)
                    let mods = UInt32((cmd ? cmdKey : 0) | (shift ? shiftKey : 0)) >> 8
                    guard UCKeyTranslate(l, code, UInt16(kUCKeyActionDown), mods, UInt32(LMGetKbdType()), OptionBits(kUCKeyTranslateNoDeadKeysMask), &dead, 4, &n, &out) == noErr,
                          n == 1, let u = UnicodeScalar(out[0]) else { continue }
                    if k[Character(u)] == nil { k[Character(u)] = (code, shift) }
                }
            }
        }
        // on lots of keyboards you can't type [ without option, so macOS moves ⌘[ to another key
        if cmd, !k.isEmpty, let id = TISGetInputSourceProperty(s, kTISPropertyInputSourceID).map({ Unmanaged<CFString>.fromOpaque($0).takeUnretainedValue() as String }) {
            for c in us.keys where k[c] == nil { if let m = moved(c, id), let there = k[m] { k[c] = there } }
        }
        if cmd, k["="] == nil { k["="] = k["+"] }   // zooming in, either way
        return k
    }
    private static let shortcuts: AnyClass? = {
        dlopen("/System/Library/PrivateFrameworks/TextInput.framework/TextInput", RTLD_LAZY)
        guard let c: AnyClass = NSClassFromString("TIKeyboardShortcut"), class_getClassMethod(c, #selector(TIShortcut.make)) != nil, class_getClassMethod(c, #selector(TIShortcut.localized)) != nil,
              class_getInstanceMethod(c, NSSelectorFromString("keyEquivalent")) != nil else { return nil }
        return c
    }()
    private static func moved(_ c: Character, _ layout: String) -> Character? {
        guard let t = shortcuts.map({ unsafeBitCast($0 as AnyObject, to: TIShortcut.self) }), let s = t.make(String(c), 1 << 20),
              let there = t.localized(s, layout.replacingOccurrences(of: "com.apple.keylayout.", with: ""))?.value(forKey: "keyEquivalent") as? String, there.count == 1 else { return nil }
        return there.first
    }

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

    static let pad: [CGKeyCode] = [82, 83, 84, 85, 86, 87, 88, 89, 91, 92]   // numbers, on every keyboard there is
    // you've got a cursor somewhere
    static var typing: Bool {
        var e: CFTypeRef?, r: CFTypeRef?
        let found = AXUIElementCopyAttributeValue(AXUIElementCreateSystemWide(), kAXFocusedUIElementAttribute as CFString, &e)
        if found == .cannotComplete { return true }   // it's not saying, so better not type into it
        guard found == .success, let e else { return false }
        if AXUIElementCopyAttributeValue(e as! AXUIElement, kAXRoleAttribute as CFString, &r) == .cannotComplete { return true }
        guard let r = r as? String else { return false }
        return [kAXTextAreaRole, kAXTextFieldRole, kAXComboBoxRole].contains(r)
    }

    // words and emoji, whatever the keyboard layout
    static func type(_ s: String) {
        let src = CGEventSource(stateID: .privateState), u = Array(s.utf16)
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: src, virtualKey: 0, keyDown: down)
            e?.flags = []
            e?.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u)
            e?.post(tap: .cghidEventTap)
        }
    }

    static func running(_ app: String) -> Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: app).isEmpty }
    static func link(_ url: String) { DispatchQueue.main.async { if let u = URL(string: url) { NSWorkspace.shared.open(u) } } }
    static func open(_ app: String) {
        DispatchQueue.main.async { if let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app) { NSWorkspace.shared.open(u) } }
    }
    static func missionControl() { open("com.apple.exposelauncher") }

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

    // muted, or all the way down. you can't hear the difference
    static var silent: Bool { muted || volume < 0.005 }
    static func hush(_ on: Bool) {
        if on {
            loud = max(volume, 3.0 / 16)
            muted = true
            if !muted { volume = 0 }   // some speakers don't have a mute
        } else {
            muted = false
            if volume < 0.005 { volume = loud }
        }
    }
    private static var loud = 3.0 / 16   // where it goes back to if it was all the way down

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

    // --- applescript. only once you've said yes to that app, Permissions does the asking ---
    private static var compiled: [String: NSAppleScript] = [:]
    static func script(_ app: String, _ src: String, keep: Bool = false) -> (NSAppleEventDescriptor?, denied: Bool) {
        let ok = Permissions.check(app)
        guard ok == .on else { return (nil, ok != .closed) }
        // everything waits in line behind this, so don't give a stuck app the usual two minutes
        let s = compiled[src] ?? NSAppleScript(source: "with timeout of 2 seconds\n\(src)\nend timeout")
        if keep { compiled[src] = s }
        var err: NSDictionary?
        let r = s?.executeAndReturnError(&err)
        return (err == nil ? r : nil, err?[NSAppleScript.errorNumber] as? Int == -1743)
    }
    static let needsOK = "Allow in Trackbar's settings"
}
