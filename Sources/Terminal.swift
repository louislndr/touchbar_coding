import AppKit

/// Talks to Terminal.app: which tab is in front, and key presses into it.
enum Terminal {
    static let bundleID = "com.apple.Terminal"
    static var isFront: Bool { NSWorkspace.shared.frontmostApplication?.bundleIdentifier == bundleID }
    static var isRunning: Bool { !NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).isEmpty }
    /// When a key was last sent.
    private(set) static var pressed = Date.distantPast
    static let queue = DispatchQueue(label: "claudebar.terminal")

    /// Reads the selected tab. Gives nil if Terminal doesn't answer.
    static func read(_ done: @escaping (Screen?) -> Void) {
        queue.async {
            var screen: Screen?
            // The tab is checked again afterwards, in case it changed in between.
            if let tty = get("ttty"), let text = get("pcnt"), get("ttty") == tty {
                screen = Screen(tty: tty.replacingOccurrences(of: "/dev/", with: ""), text: text)
            }
            DispatchQueue.main.async { done(screen) }
        }
    }

    /// Like `read`, but gives the plain text, and not on the main thread.
    static func readText(_ done: @escaping (String?, String?) -> Void) {
        queue.async { let text = get("pcnt"), tty = get("ttty"); done(tty?.replacingOccurrences(of: "/dev/", with: ""), text) }
    }

    /// Gets a property of the selected tab of the front window. These are plain Apple events, because
    /// NSAppleScript can hang when it isn't on the main thread.
    private static func get(_ property: String) -> String? {
        let window = object("cwin", "indx", NSAppleEventDescriptor(int32: 1), in: .null())
        let tab = object("prop", "prop", NSAppleEventDescriptor(typeCode: code("tcnt")), in: window)
        return send(object("prop", "prop", NSAppleEventDescriptor(typeCode: code(property)), in: tab))?.stringValue
    }

    /// Every tab of every window: its terminal, what it shows, and its window's title.
    static func readAll(_ done: @escaping ([(tty: String, text: String, title: String)]) -> Void) {
        queue.async {
            func list(_ property: String, _ c: NSAppleEventDescriptor) -> [[String]] {
                guard let r = send(object("prop", "prop", NSAppleEventDescriptor(typeCode: code(property)), in: c)), r.numberOfItems > 0 else { return [] }
                return (1...r.numberOfItems).map { i in
                    guard let d = r.atIndex(i) else { return [] }
                    return d.descriptorType == code("list") ? (0..<d.numberOfItems).map { d.atIndex($0 + 1)?.stringValue ?? "" } : [d.stringValue ?? ""]
                }
            }
            let windows = every("cwin", in: .null()), tabs = every("ttab", in: windows)
            let ttys = list("ttty", tabs), texts = list("pcnt", tabs), titles = list("pnam", windows)
            var out: [(tty: String, text: String, title: String)] = []
            // The order has to be the same before and after, or the texts could belong to other tabs.
            if ttys.map(\.count) == texts.map(\.count), list("ttty", tabs) == ttys {
                for (w, row) in ttys.enumerated() {
                    for (t, tty) in row.enumerated() {
                        out.append((tty.replacingOccurrences(of: "/dev/", with: ""), texts[w][t], row.count == 1 && titles.count == ttys.count ? titles[w].first ?? "" : ""))
                    }
                }
            }
            DispatchQueue.main.async { done(out) }
        }
    }

    /// Only which tab is in front: quick enough to ask often.
    static func readFront(_ done: @escaping (String?) -> Void) {
        queue.async { let t = get("ttty")?.replacingOccurrences(of: "/dev/", with: ""); DispatchQueue.main.async { done(t) } }
    }

    /// Types into a tab without bringing it to the front. Terminal adds a Return at the end.
    static func write(_ text: String, to tty: String, _ done: @escaping (Bool) -> Void = { _ in }) {
        queue.async {
            var ok = false
            let ids = send(object("prop", "prop", NSAppleEventDescriptor(typeCode: code("ID  ")), in: every("cwin", in: .null())))
            for i in 0..<(ids?.numberOfItems ?? 0) where !ok {
                guard let id = ids?.atIndex(i + 1) else { continue }
                let window = object("cwin", "ID  ", id, in: .null())
                let ttys = send(object("prop", "prop", NSAppleEventDescriptor(typeCode: code("ttty")), in: every("ttab", in: window)))
                for n in 0..<max(1, ttys?.numberOfItems ?? 0) where (ttys?.atIndex(n + 1) ?? ttys)?.stringValue == "/dev/" + tty {
                    let e = event("dosc")
                    e.setParam(NSAppleEventDescriptor(string: text), forKeyword: code("----"))
                    e.setParam(object("ttab", "indx", NSAppleEventDescriptor(int32: Int32(n + 1)), in: window), forKeyword: code("kfil"))
                    ok = (try? e.sendEvent(options: [.waitForReply, .neverInteract], timeout: 3)) != nil
                    break
                }
            }
            DispatchQueue.main.async { done(ok) }
        }
    }

    private static func every(_ kind: String, in c: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        object(kind, "indx", NSAppleEventDescriptor(descriptorType: code("abso"), data: withUnsafeBytes(of: code("all ")) { Data($0) })!, in: c)
    }

    private static func event(_ id: String) -> NSAppleEventDescriptor {
        NSAppleEventDescriptor(eventClass: code("core"), eventID: code(id), targetDescriptor: NSAppleEventDescriptor(bundleIdentifier: bundleID),
                               returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
    }

    private static func send(_ what: NSAppleEventDescriptor) -> NSAppleEventDescriptor? {
        let e = event("getd")
        e.setParam(what, forKeyword: code("----"))
        return (try? e.sendEvent(options: [.waitForReply, .neverInteract], timeout: 2))?.paramDescriptor(forKeyword: code("----"))
    }

    private static func object(_ kind: String, _ form: String, _ data: NSAppleEventDescriptor, in container: NSAppleEventDescriptor) -> NSAppleEventDescriptor {
        let r = NSAppleEventDescriptor.record()
        r.setDescriptor(NSAppleEventDescriptor(typeCode: code(kind)), forKeyword: code("want"))
        r.setDescriptor(NSAppleEventDescriptor(enumCode: code(form)), forKeyword: code("form"))
        r.setDescriptor(data, forKeyword: code("seld"))
        r.setDescriptor(container, forKeyword: code("from"))
        return r.coerce(toDescriptorType: code("obj "))!
    }

    private static func code(_ s: String) -> OSType { s.utf8.reduce(0) { $0 << 8 | OSType($1) } }

    static func select(tty: String) {
        guard tty.range(of: "^ttys[0-9]+$", options: .regularExpression) != nil else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-e", """
            tell application id "\(bundleID)"
                repeat with w in windows
                    repeat with t in tabs of w
                        if tty of t is "/dev/\(tty)" then
                            set selected of t to true
                            set index of w to 1
                            activate
                            return
                        end if
                    end repeat
                end repeat
            end tell
            """]
        try? p.run()
    }

    struct Key { let code: CGKeyCode; var flags: CGEventFlags = [] }
    static let esc = Key(code: 53), enter = Key(code: 36), down = Key(code: 125), up = Key(code: 126)
    static let ctrlS = Key(code: 1, flags: .maskControl)
    static let shiftTab = Key(code: 48, flags: .maskShift)

    /// To Terminal, unless another app is given.
    static func press(_ keys: [Key], in other: NSRunningApplication? = nil) {
        guard let app = other ?? NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { return }
        pressed = Date()
        let pid = app.processIdentifier
        queue.async {
            for k in keys {
                for isDown in [true, false] {
                    let e = CGEvent(keyboardEventSource: nil, virtualKey: k.code, keyDown: isDown)
                    e?.flags = k.flags
                    e?.postToPid(pid)
                }
                usleep(40_000)
            }
        }
    }

    static func type(_ text: String) {
        pressed = Date()
        guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first else { return }
        for isDown in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: isDown)
            let u = Array(text.utf16)
            e?.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u)
            e?.postToPid(app.processIdentifier)
        }
    }
}
