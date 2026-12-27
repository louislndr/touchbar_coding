import AppKit
import ApplicationServices

/// `--demo` shows the latest session whatever app is in front, and never presses keys.
let demo = CommandLine.arguments.contains("--demo")

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let view = BarView()
    private var bar: TouchBarController!
    private var sessions: [String: Session] = [:]
    private var latest: String?
    private var frontTTY: String?
    private var enabled = UserDefaults.standard.object(forKey: "enabled") as? Bool ?? true
    private var statusItem: NSStatusItem!
    private var source: DispatchSourceRead?
    private var timer: Timer?
    private var drawn = ""
    private var note = "", followed: String?
    /// The one you tapped, until you go to another tab.
    private var pinned: String?, glance: Timer?
    /// All agents at once. Stays on until you tap one.
    private var overview = demo ? ProcessInfo.processInfo.environment["CLAUDEBAR_OVERVIEW"] != nil : UserDefaults.standard.bool(forKey: "overview") {
        didSet { if !demo { UserDefaults.standard.set(overview, forKey: "overview") } }
    }
    private var everywhere = UserDefaults.standard.object(forKey: "everywhere") as? Bool ?? true
    /// Per agent: used percentage and reset time of the "5h" and "7d" limits. Kept for the next launch.
    private var limits = demo ? [:] : UserDefaults.standard.dictionary(forKey: "limits") as? [String: [String: [Double]]] ?? [:]
    /// Each terminal tab keeps its place on the bar for as long as it has an agent.
    private var settle: Timer?
    private var answering = false       // a text answer is being typed
    private var switching = false, taps = 0
    private var lastApp = ""
    private var reading = false, scans = 0
    private var fast: Timer?, beat = 0, climbed = Date.distantPast, lastTokens: String?
    private var armedAt = Date.distantPast
    private let sockPath = ProcessInfo.processInfo.environment["CLAUDEBAR_SOCK"]
        ?? NSHomeDirectory() + "/Library/Application Support/ClaudeBar/bar.sock"

    private var trusted: Bool { demo || AXIsProcessTrusted() }
    private var current: Session? {
        if demo, let s = latest.flatMap({ sessions[$0] }) { return s }
        let selected = sessions.values.first { $0.tty == frontTTY }
        if let p = pinned, let s = sessions[p] { return s }
        if Terminal.isFront, let selected { return selected }
        // In another app, or a tab without an agent: the one that needs you, or else the one that's working. It stays on one as long as it can.
        let all = sessions.values.sorted { ($0.tty, $0.id) < ($1.tty, $1.id) }, before = all.first { $0.id == followed }
        for fits in [{ (s: Session) in s.waiting }, { $0.phase.isWorking }] {
            if let b = before, fits(b) { return b }
            if let s = all.first(where: fits) { return s }
        }
        return before ?? selected ?? all.first
    }

    func applicationDidFinishLaunching(_ n: Notification) {
        bar = TouchBarController(view: view)
        view.onGrid = { [weak self] in self?.toggleOverview() }
        view.onEsc = { if !demo { Terminal.press([Terminal.esc], in: NSWorkspace.shared.frontmostApplication) } }
        setupMenu()
        listen()
        if !demo {
            AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary)
            NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(tick), name: NSWorkspace.didActivateApplicationNotification, object: nil)
        }
        timer = Timer.scheduledTimer(timeInterval: 1, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        timer?.tolerance = 0.2
        // Notice quickly that you went to another tab.
        glance = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
            guard let self, !demo, Terminal.isFront, !self.glancing else { return }
            self.glancing = true
            Terminal.readFront { t in
                self.glancing = false; self.moved(to: t)
                self.blind = t == nil ? self.blind + 1 : 0
                if self.blind == 3 { self.frontTTY = nil; self.tick() }      // the last window was closed
            }
        }
        glance?.tolerance = 0.1
    }

    func applicationWillTerminate(_ n: Notification) { bar.hide(); unlink(sockPath) }

    private var glancing = false, blind = 0
    private func moved(to tty: String?) {
        guard let tty, tty != frontTTY else { return }
        frontTTY = tty; pinned = nil
        dropClosed()
        render(); readScreen()
    }

    // MARK: - Events from Claude Code

    private func listen() {
        let dir = (sockPath as NSString).deletingLastPathComponent
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        unlink(sockPath)
        let fd = socket(AF_UNIX, SOCK_DGRAM, 0)
        var addr = sockaddr_un(); addr.sun_family = sa_family_t(AF_UNIX)
        withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: sockPath.utf8.prefix($0.count - 1)) }
        let ok = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { Darwin.bind(fd, $0, socklen_t(MemoryLayout<sockaddr_un>.size)) }
        }
        guard ok == 0 else { NSLog("ClaudeBar: can't open \(sockPath): \(String(cString: strerror(errno)))"); return }
        chmod(sockPath, 0o600)
        _ = fcntl(fd, F_SETFL, O_NONBLOCK)
        let s = DispatchSource.makeReadSource(fileDescriptor: fd, queue: .main)
        s.setEventHandler { [weak self] in
            var buf = [UInt8](repeating: 0, count: 8192)
            while true {
                let n = recv(fd, &buf, buf.count, 0)
                guard n > 0 else { break }
                if let j = (try? JSONSerialization.jsonObject(with: Data(buf[0..<n]))) as? [String: Any] { self?.receive(j) }
            }
        }
        s.resume()
        source = s
    }

    /// By process: where agents started in the home folder work. Kept for the next launch.
    private static var works = UserDefaults.standard.dictionary(forKey: "works") as? [String: String] ?? [:]

    private func receive(_ j: [String: Any]) {
        guard let sid = j["sid"] as? String else { return }
        if let l = j["limits"] as? [String: [Double]], !l.isEmpty { limits[j["by"] as? String ?? ""] = l; if !demo { UserDefaults.standard.set(limits, forKey: "limits") } }
        guard demo || j["tty"] is String else { return }     // not in a terminal: nothing to show or tap
        let id = j[demo ? "tab" : "tty"] as? String ?? sid
        if j["e"] as? String == "SessionEnd" { if sessions[id]?.conversation == sid { sessions[id] = nil }; render(); return }
        // One session per tab: a new one replaces what was there before (/clear, restart).
        if demo, j["e"] as? String == "Front" { latest = nil; render(); return }   // a plain tab in front
        let before = sessions[id] ?? sessions.values.first { !demo && $0.tty == j["tty"] as? String }
        if !demo, let t = j["tty"] as? String { sessions = sessions.filter { $0.key == id || $0.value.tty != t } }
        var s = sessions[id].flatMap { $0.conversation == sid ? $0 : nil } ?? Session(id: id)
        if let old = before { s.opened = old.opened; if s.ask == nil, old.pid == (j["pid"] as? Int).map(Int32.init) { s.ask = old.ask } }
        s.conversation = sid
        if s.work == nil, !demo { s.work = Self.works[String(j["pid"] as? Int ?? 0)] }
        s.apply(j)
        if !demo, let d = Agents.opened(s.pid) { s.opened = d }
        if !demo, let w = s.work, Self.works[String(s.pid)] != w {
            Self.works = Self.works.filter { kill(Int32($0.key) ?? 0, 0) == 0 }
            Self.works[String(s.pid)] = w
            UserDefaults.standard.set(Self.works, forKey: "works")
        }
        if demo, let cut = s.project.firstIndex(of: "#") { s.topic = String(s.project[s.project.index(after: cut)...]); s.project = String(s.project[..<cut]) }
        sessions[id] = s
        latest = id
        render()
        // The screen changes just after the event.
        if s.waiting || !s.phase.isWorking { for t in [0.25, 0.7] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.tick() } } }
    }

    private func dropClosed() { sessions = sessions.filter { $0.value.pid == 0 || kill($0.value.pid, 0) == 0 || errno == EPERM } }

    @objc private func tick() {
        dropClosed()
        if bar.isShown { view.refreshMascot() }
        if demo, let s = current, let text = try? String(contentsOfFile: sockPath + ".screen", encoding: .utf8) { sync(Screen(tty: s.tty, text: text)) }
        guard !demo, Terminal.isRunning, Terminal.isFront || everywhere else { return render() }
        readScreen()
        scans += 1
        if scans % 2 == 1 { findAgents() }
    }

    /// Adds agents that haven't sent anything, and follows the ones in other tabs.
    private var asked = Set<Int32>()
    private func findAgents() {
        let running = Agents.running(), codex = running.filter { $0.agent == .codex }.map { a in (a.tty, a.path, a.start, sessions.values.first { $0.tty == a.tty }?.topic) }
        if !codex.isEmpty, scans % 4 == 1 {
            Terminal.queue.async {
                let found = Codex.read(codex)
                DispatchQueue.main.async { [weak self] in
                    guard let self else { return }
                    if !found.limits.isEmpty { self.limits["codex"] = found.limits }
                    for (id, s) in self.sessions where s.agent == .codex {
                        guard let i = found.infos[s.tty] else { if s.file != nil { self.sessions[id]?.file = nil; self.sessions[id]?.revision += 1 }; continue }
                        if i.folder != s.file?.folder { self.sessions[id]?.revision += 1 }
                        self.sessions[id]?.file = i
                        if let m = i.mode, s.wanted == nil, Date() > s.held { self.sessions[id]?.mode = m }
                    }
                }
            }
        }
        // Read once: after that, each request comes with an event.
        for s in sessions.values where s.agent == .claude && s.ask == nil && s.pid > 0 && !asked.contains(s.pid) {
            asked.insert(s.pid)
            Terminal.queue.async {
                let a = Agents.asked(s.pid)
                DispatchQueue.main.async { [weak self] in 
                    // By process: its first event may have replaced the session meanwhile.
                    guard let self, let id = self.sessions.first(where: { $0.value.pid == s.pid })?.key, self.sessions[id]?.ask == nil else { return }
                    self.sessions[id]?.ask = a
                }
            }
        }
        for a in running where !sessions.values.contains(where: { $0.tty == a.tty }) {
            var s = Session(id: "found-\(a.tty)-\(a.pid)")
            s.tty = a.tty; s.pid = a.pid; s.opened = a.start; s.agent = a.agent; s.project = Agents.project(a.path) ?? (a.path as NSString).lastPathComponent
            s.work = Self.works[String(a.pid)]
            sessions[s.id] = s
        }
        if settle?.isValid != true, let id = sessions.values.first(where: { $0.agent == .codex && $0.wanted != nil })?.id { setCodexMode(id) }
        readTabs()
    }

    private func readTabs() {
        guard !sessions.isEmpty else { return }
        Terminal.readAll { [weak self] tabs in
            guard let self else { return }
            for t in tabs {
                guard let id = self.sessions.values.first(where: { $0.tty == t.tty })?.id else { continue }
                if self.sessions[id]?.agent == .claude, let topic = Agents.topic(t.title), topic != self.sessions[id]?.topic { self.sessions[id]?.topic = topic; self.sessions[id]?.revision += 1 }
                if self.overviewOn || t.tty != self.frontTTY { self.sync(Screen(tty: t.tty, text: t.text)) }
            }
            self.render()
        }
    }

    /// Keeps the token count as smooth as on screen: 12 reads a second while it climbs, 4 while it's still.
    private func follow(_ on: Bool) {
        guard on, !demo else { fast?.invalidate(); fast = nil; return }
        guard fast == nil else { return }
        fast = Timer.scheduledTimer(withTimeInterval: 1.0 / 12, repeats: true) { [weak self] _ in
            guard let self else { return }
            self.beat += 1
            guard !self.overviewOn, let s = self.current, s.tty == self.frontTTY else { if self.beat % 8 == 0 { self.readTabs() }; return }
            if self.beat % 6 == 0 { self.readScreen() }
            else if Terminal.isFront, !s.waiting, Date().timeIntervalSince(self.climbed) < 1.5 || self.beat % 3 == 0 { self.readStatus(s) }
        }
    }

    /// Only the time and tokens, which is much less work than reading everything.
    private func readStatus(_ s: Session) {
        guard !reading else { return }
        reading = true
        Terminal.readText { [weak self] tty, text in
            let q = text.map(Screen.quick)
            DispatchQueue.main.async {
                guard let self else { return }
                self.reading = false
                guard tty == s.tty, let q, q.verb != nil, self.sessions[s.id]?.phase.isWorking == true else { return }
                if q.info != self.sessions[s.id]?.info { self.climbed = Date() }
                self.sessions[s.id]?.verb = q.verb; self.sessions[s.id]?.info = q.info
                if let now = self.sessions[s.id], self.current?.id == s.id { self.view.setTitle(self.look(now).title + self.note, self.title(now)) }
            }
        }
    }

    private func readScreen() {
        guard !reading, Terminal.isRunning else { return }
        reading = true
        Terminal.read { [weak self] screen in
            guard let self else { return }
            self.reading = false
            self.moved(to: screen?.tty)
            if let screen { self.sync(screen) }
            self.render()
        }
    }

    /// What's on screen wins over what the events said.
    private func sync(_ screen: Screen) {
        guard let id = demo ? latest : sessions.values.first(where: { $0.tty == screen.tty })?.id, var s = sessions[id] else { return }
        if s.agent == .claude, !switching, let m = screen.mode { s.mode = m }
        let tokens = screen.info?.components(separatedBy: " · ").first { $0.hasSuffix("tokens") }
        if demo || screen.tty == frontTTY, tokens != lastTokens { lastTokens = tokens; climbed = Date() }
        if screen.verb != nil, s.phase == .ready { s.set(.thinking) }      // ClaudeBar started in the middle of a turn
        if let m = screen.model { s.model = m }
        if s.agent == .codex, screen.codexInput != nil { s.topic = screen.thread }
        if s.found { s.activity = screen.activity }
        if screen.verb != nil { s.verb = screen.verb; s.info = screen.info }
        // Long lists (/model, /resume) are easier to use in the terminal. Codex's mode lists are never shown:
        // they flash by while the mode changes.
        let menu = screen.menu.flatMap { $0.options.count <= 5 || s.phase.needsYou ? $0 : nil }.flatMap { s.agent == .codex && Codex.isModeList($0) ? nil : $0 }
        if menu?.options != s.menu?.options { s.revision += 1 }
        s.menu = menu
        // Answered in the terminal: the box you type in is back.
        if s.phase.needsYou, menu == nil, screen.input != nil || screen.codexInput != nil {
            s.gone += 1
            if s.gone >= (screen.verb != nil ? 2 : 6) { s.gone = 0; s.set(.thinking) }
        } else { s.gone = 0 }
        if s.found {
            if screen.verb != nil {
                if !s.phase.isWorking { s.turnStart = Date(); s.set(.thinking) }
                s.quiet = nil
            } else if s.agent == .codex, s.phase.isWorking, screen.above != s.above {
                s.quiet = nil       // no "Working" line while it writes its answer
            } else if s.phase.isWorking, screen.menu == nil {
                let since = s.quiet ?? Date(); s.quiet = since
                if Date().timeIntervalSince(since) > 1.5 { s.quiet = nil; s.set(.done(seconds: Int(since.timeIntervalSince(s.turnStart)), background: 0)) }
            }
        }
        s.above = screen.above
        sessions[id] = s
    }

    // MARK: - Drawing

    private func render() {
        let waiting = sessions.values.filter(\.waiting).count
        statusItem.button?.title = waiting > 0 ? " \(waiting)" : ""
        let app = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
        // Music apps keep the Touch Bar for lyrics and controls, unless an agent needs you.
        let elsewhere = everywhere && !sessions.isEmpty && (waiting > 0 || !["com.apple.Music", "com.spotify.client"].contains(app))
        guard enabled, trusted, demo || Terminal.isFront || (Terminal.isRunning && elsewhere) else {
            bar.hide(); drawn = ""; follow(false); return
        }
        if app != lastApp { lastApp = app; if !demo { bar.hide() } }       // back on top of other Touch Bar apps
        if sessions.isEmpty {
            follow(false)
            if !demo, frontTTY == nil { bar.hide(); drawn = ""; return }       // no terminal open: the normal Touch Bar
            if drawn != "none" {
                drawn = "none"
                view.show(agent: .claude, mood: .idle, tool: "", mark: "✻", color: Style.dim, title: "No agents running", detail: "Type claude or codex to start one", bright: false, working: false, buttons: [])
            }
            return bar.show()
        }
        view.setGrid(sessions.count > 1 ? arranged().map(stateColor) : [], on: overview)
        if overviewOn { return renderOverview() }
        guard let s = current else { return }
        followed = s.id
        follow(s.phase.isWorking || s.waiting)
        let key = "\(s.id)|\(s.revision)|\(s.mode ?? "")\(s.wanted ?? "")|\(usage(s.agent)?.text ?? "")"
        if key == drawn { view.setTitle(look(s).title + note, title(s)); view.setDetail(place(s)); return bar.show() }
        if !drawn.hasPrefix("\(s.id)|\(s.revision)|") { armedAt = Date().addingTimeInterval(0.4) }
        drawn = key
        note = ""
        let l = look(s)
        var bright = false
        // A prompt gets all the room, so more of the command fits.
        var b = corner(s) + buttons(s)
        if case .permission(_, _, let risky, let long) = s.phase {
            bright = true
            if long || !view.fits(detail(s), b) {
                if !risky { note = " (read the rest in the terminal)" }
                for i in b.indices { b[i].filled = false }      // don't suggest allowing what you can't see
            }
        }
        if case .reply = s.phase { bright = true }
        view.show(agent: s.agent, mood: mood(s), tool: s.kind, mark: l.mark, color: l.color, title: l.title + note, detail: place(s), name: title(s),
                  bright: bright, working: s.phase.isWorking && s.menu == nil, buttons: b)
        bar.show()
    }

    /// Since when each project is on the bar: it keeps its place until its last agent closes.
    private var since: [String: Date] = [:]

    /// The agents in the order they were opened, with the same project together. Nothing else moves them.
    private func arranged() -> [Session] {
        let all = sessions.values.sorted { ($0.opened, $0.tty, $0.id) < ($1.opened, $1.tty, $1.id) }, names = Set(all.map(\.name))
        since = since.filter { names.contains($0.key) }
        for s in all { since[s.name] = min(since[s.name] ?? s.opened, s.opened) }
        return all.enumerated().sorted { (since[$0.element.name]!, $0.element.name, $0.offset) < (since[$1.element.name]!, $1.element.name, $1.offset) }.map(\.element)
    }

    /// Its name, with a number when others have the same one: 1 was opened first.
    private func number(_ s: Session) -> String {
        let same = arranged().filter { $0.name == s.name }
        return same.count > 1 ? " #\((same.firstIndex { $0.id == s.id } ?? 0) + 1)" : ""
    }

    private var overviewOn: Bool { overview && sessions.count > 1 }

    /// The same for Claude and Codex.
    private func stateColor(_ s: Session) -> NSColor {
        if s.waiting { return Style.yellow }
        switch s.phase {
        case .done: return Style.green
        case .failed: return Style.red
        default: return s.phase.isWorking ? Style.blue : Style.dim
        }
    }

    private func toggleOverview() {
        overview.toggle()
        render()
        if !demo { readTabs() }
    }

    private func renderOverview() {
        let all = arranged(), room = bar.full ? 5 : 3
        // More than fit: one card stands for the rest, so none of the others move.
        let first = all.count > room ? room - 1 : all.count, rest = all.dropFirst(first)
        var cards = all.prefix(first).map(card)
        if let next = rest.first(where: \.waiting) ?? rest.first {
            let ask = rest.filter(\.waiting).count, busy = rest.filter { !$0.waiting && $0.phase.isWorking }.count, idle = rest.count - ask - busy
            let parts = [(ask, "asking"), (busy, "working"), (idle, "idle")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)" }
            cards.append(Card(id: "more", agent: next.agent, mood: mood(next), tool: next.kind, name: "\(rest.count) more", number: "", state: ask > 0 ? "Asking" : busy > 0 ? "Working" : "Ready",
                              color: ask > 0 ? Style.yellow : busy > 0 ? Style.blue : Style.dim, time: "", helpers: 0, about: parts[0], busy: false,
                              waiting: ask > 0, front: rest.contains { $0.id == selected }) { [weak self] in self?.open(next) })
        }
        drawn = "overview"
        follow(all.contains { $0.waiting || $0.phase.isWorking })
        // Both limits, one per line.
        let lines = [usage(.claude), usage(.codex)].map { $0 ?? ("", Style.dim) }
        view.show(cards: cards, corner: BarButton(title: "", at: Place.corner, lines: lines) {})
        bar.show()
    }

    /// The one you tapped, or else the one in the terminal in front.
    private var selected: String? { demo ? latest : pinned.flatMap { sessions[$0]?.id } ?? sessions.values.first { $0.tty == frontTTY }?.id }

    /// Opens one agent from the overview, on the bar and on screen.
    private func open(_ s: Session) {
        overview = false; pinned = s.id
        if !demo { Terminal.select(tty: s.tty) }
        render()
        if !demo { readTabs() }
    }

    private func card(_ s: Session) -> Card {
        // The same words, in the same places, for Claude and Codex. On top the state, below it what that's about.
        // The line of its own page, shortened.
        var state = "Ready", about = place(s), time = ""
        switch s.phase {
        case .permission, .reply: state = "Asking"
        case .question(let q, _): state = "Asking"; about = q
        case .plan: state = "Asking"; about = "Is this plan OK?"
        case .thinking, .tool, .compacting:
            state = s.doingWord
            about = Session.about(about)
            time = s.info?.components(separatedBy: " · ").first ?? clock(Int(Date().timeIntervalSince(s.turnStart)))
        case .done(let n, _): state = "Done"; time = clock(n)
        case .stopped: state = "Stopped"
        case .failed: state = "Failed"
        case .ready: break
        }
        if !s.phase.needsYou, let q = s.menu?.question { state = "Asking"; about = q }
        return Card(id: s.id, agent: s.agent, mood: mood(s), tool: s.kind, name: s.name, number: number(s).trimmingCharacters(in: .whitespaces), state: state, color: state == "Asking" ? Style.yellow : stateColor(s), time: time,
                    helpers: s.helping, about: about, busy: s.phase.isWorking, waiting: s.waiting, front: s.id == selected) { [weak self] in self?.open(s) }
    }


    private func look(_ s: Session) -> (mark: String, color: NSColor, title: String) {
        let time = clock(Int(Date().timeIntervalSince(s.turnStart)))
        if s.menu != nil, !s.phase.needsYou { return ("?", Style.yellow, s.menu?.question ?? "Choose one") }
        switch s.phase {
        case .ready: return (s.agent == .codex ? "›" : "✻", Style.dim, "Ready")
        case .thinking, .tool: return (s.agent == .codex ? "•" : "✻", Style.accent(s.agent), "\(s.verb ?? (s.agent == .codex ? "Working" : "Thinking…")) (\(s.info ?? time))")
        case .compacting: return ("✻", Style.claude, "\(s.verb ?? "Compacting conversation…") (\(s.info ?? time))")
        case .permission(let t, _, let risky, _):
            let what = t.isEmpty ? "Needs your OK" : t == "Bash" ? "Run this command?" : "Allow \(t == "apply_patch" ? "Edit" : t.components(separatedBy: "__").last ?? t)?"
            return (risky ? "!" : "?", risky ? Style.red : Style.yellow, what + (risky ? " (careful, this can delete or overwrite things)" : ""))
        case .question(let q, _): return ("?", Style.yellow, q)
        case .plan: return ("?", Style.yellow, "Plan ready")
        case .done(let n, let bg): return ("⏺", Style.green, "Done in \(clock(n))" + (bg > 0 ? " (\(bg) still running in background)" : s.summary.isEmpty ? "" : " (\(s.summary))"))
        case .reply: return ("?", Style.yellow, s.agent == .codex ? "Codex is asking" : "Claude is asking")
        case .stopped: return ("⏺", Style.dim, "Interrupted")
        case .failed: return ("⏺", Style.red, "Something went wrong")
        }
    }

    private func mood(_ s: Session) -> Mood {
        if s.menu != nil, !s.phase.needsYou { return .asking }
        switch s.phase {
        case .ready: return .idle
        case .thinking, .compacting: return .thinking
        case .tool: return .working
        case .permission(_, _, let risky, _): return risky ? .alarmed : .asking
        case .question, .plan, .reply: return .asking
        case .done: return .done
        case .stopped: return .sleeping
        case .failed: return .failed
        }
    }

    private func clock(_ n: Int) -> String { n < 60 ? "\(n)s" : "\(n / 60)m \(n % 60)s" }

    private func detail(_ s: Session) -> String {
        if !s.phase.needsYou, let c = s.menu?.subject { return c }
        switch s.phase {
        case .permission(let t, let target, _, _): return t == "Bash" ? "$ " + target : target
        case .question(_, let o): return choiceWidth(s.menu?.options.count ?? max(1, o.count)) == nil || (o.isEmpty && s.menu == nil) ? "Answer in the terminal" : s.name
        case .reply(let q): return q
        case .tool(_, let text): return text
        case .plan: return "Review it in the terminal"
        case .thinking where s.found: return s.activity ?? s.file?.doing.map { "Bash(\($0))" } ?? s.name
        case .thinking, .compacting: return s.name
        case .failed: return "See the terminal"
        case .done: return s.said ?? s.name
        default: return s.name
        }
    }

    /// The project next to the title. A prompt needs that room.
    private func title(_ s: Session) -> String { s.phase.needsYou ? "" : s.name + number(s) }

    /// What the terminal says it's doing. Between two steps the last one stays, and otherwise it's what you asked.
    private func place(_ s: Session) -> String {
        let d = detail(s)
        guard d == s.name else { return d }
        if s.phase.needsYou { return s.name + number(s) }
        return (s.phase.isWorking ? s.activity ?? s.step : nil) ?? (s.agent == .codex ? s.file?.ask : s.ask) ?? (!demo && scans < 15 ? "Loading…" : "Nothing asked yet")
    }

    /// What's left of the 5-hour and weekly limits. Near the end: when it starts over.
    private func usage(_ a: Agent) -> (text: String, color: NSColor)? {
        let now = Date().timeIntervalSince1970, mark = a == .codex ? "› " : "✻ "
        let left = ["5h", "7d"].compactMap { k -> (name: String, left: Int, resets: Double)? in
            guard let v = limits[a.rawValue]?[k], v.count == 2, v[1] > now else { return nil }
            return (k, max(0, Int((100 - v[0]).rounded(.down))), v[1] - now)
        }
        guard let low = left.min(by: { $0.left < $1.left }) else { return nil }
        if low.left > 20 {
            let parts = left.map { "\($0.name) \($0.left)%" }
            return (mark + parts.joined(separator: " · "), Style.accent(a))
        }
        let m = Int(low.resets / 60), wait = m < 60 ? "\(m)m" : m < 1440 ? "\(m / 60)h\(m % 60)m" : "\(m / 1440)d\(m % 1440 / 60)h"
        return ("\(mark)\(low.name) \(low.left)% · \(wait)", low.left <= 10 ? Style.red : Style.accent(a))
    }

    /// Usage, and the permission mode as Claude Code words it. Tapping switches the mode, except while a
    /// prompt is waiting: ⇧⇥ answers the prompt then.
    private func corner(_ s: Session) -> [BarButton] {
        let modes = ["default": "⏸ manual mode on", "plan": "⏸ plan mode on", "acceptEdits": "⏵⏵ accept edits on", "auto": "⏵⏵ auto mode on",
                     "dontAsk": "⏵⏵ don't ask on", "bypassPermissions": "⏵⏵ bypass mode on"]
        let codex = s.agent == .codex
        let shown = s.wanted ?? s.mode
        let mode = (shown.flatMap { codex ? $0 : modes[$0] } ?? "") + (s.wanted == nil ? "" : "…")
        let fixed = s.phase.needsYou || s.menu != nil
        // From calm to extreme: blue can't change anything, green asks, yellow edits, orange decides itself,
        // and the rainbow never asks.
        let colors = ["plan": Style.blue, "default": Style.green, "dontAsk": Style.green, "acceptEdits": Style.yellow, "auto": Style.orange,
                      "Read Only": Style.blue, "Ask for approval": Style.green, "Approve for me": Style.orange]
        let lines = [usage(s.agent) ?? ("", Style.dim), (mode, shown.flatMap { colors[$0] } ?? .clear)]
        return [BarButton(title: "", at: Place.corner, lines: lines, rainbow: ["bypassPermissions", "Full Access"].contains(shown)) { [weak self] in
            if fixed { return }
            if codex { self?.nextCodexMode(s.id); return }
            self?.nextMode(s.id)
        }]
    }

    private func buttons(_ s: Session) -> [BarButton] {
        var risky = false, permission = false
        if case .permission(_, _, let r, _) = s.phase { risky = r; permission = true }
        func yes(_ title: String, _ go: @escaping () -> Void) -> BarButton {
            BarButton(title: title, at: Place.first, color: risky ? Style.red : s.agent == .codex ? Style.codex : Style.text, filled: permission && !risky || s.phase.isReply, action: go)
        }
        func no(_ title: String, _ go: @escaping () -> Void) -> BarButton { BarButton(title: title, at: Place.second, action: go) }

        // The choices on screen. A plain yes-or-no always has Yes and No in the same two places. "Yes, and …" is never shortened.
        if let m = s.menu {
            let last = m.options.count - 1
            if m.options[0] == "Yes" || m.options[0].hasPrefix("Yes, proceed"), m.options[last].lowercased().hasPrefix("no") {
                let between = (1..<max(1, last)).prefix(bar.full ? 2 : 0).enumerated().map { n, i in
                    BarButton(title: clean(m.options[i]), at: (Place.tab(0).right + CGFloat(n) * 216, 210)) { [weak self] in self?.choose(s, i) }
                }
                return [yes("Yes") { [weak self] in self?.choose(s, 0) }, no("No") { [weak self] in self?.choose(s, last) }] + between
            }
            guard let width = choiceWidth(m.options.count) else { return [] }
            return m.options.enumerated().map { i, text in
                BarButton(title: clean(text), at: (Place.first.right + CGFloat(last - i) * (width + Place.gap), width)) { [weak self] in self?.choose(s, i) }
            }
        }
        switch s.phase {
        case .reply: return [yes("yes") { [weak self] in self?.say("yes", s) }, no("no") { [weak self] in self?.say("no", s) }]
        case .permission, .question, .plan: return []       // the choices appear as soon as they're on screen
        default: return []
        }
    }

    /// Without Codex's shortcut letter, like "(y)".
    private func clean(_ option: String) -> String { option.replacingOccurrences(of: #" \((\w|esc)\)$"#, with: "", options: .regularExpression) }

    /// Equal widths for a question's choices, or nil if they'd be too small to read.
    private func choiceWidth(_ n: Int) -> CGFloat? {
        let w = min(150, ((view.barWidth - 494) / CGFloat(n) - Place.gap).rounded(.down))
        return w < 66 ? nil : w
    }

    // MARK: - Key presses

    /// Runs `go` with this session's tab in front. From another app, it goes there and comes back after.
    private func reach(_ s: Session, _ go: @escaping (Screen) -> Void) {
        guard !demo else { return }
        let app = NSWorkspace.shared.frontmostApplication, away = !Terminal.isFront
        if away { Terminal.select(tty: s.tty) }
        func look(_ tries: Int) {
            Terminal.read { [weak self] screen in
                if Terminal.isFront, let screen, screen.tty == s.tty {
                    go(screen)
                    if away, let app { self?.comeBack(to: app, 40) }
                } else if away, tries > 0 { DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { look(tries - 1) } }
            }
        }
        look(25)
    }

    private func comeBack(to app: NSRunningApplication, _ tries: Int) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self, Terminal.isFront else { return }
            if tries > 0, self.switching || self.answering || Date().timeIntervalSince(Terminal.pressed) < 0.4 { return self.comeBack(to: app, tries - 1) }
            app.activate()
        }
    }

    /// Switches to the next mode up. The bar shows the new mode once it's really on.
    private func nextMode(_ id: String) {
        guard !demo else { return }
        if switching { taps = min(taps + 1, 4); return }
        guard let s = sessions[id] else { return }
        reach(s) { [weak self] screen in
            guard let self, !self.switching, let mode = screen.mode else { return }
            self.switching = true
            self.step(id, s.tty, ModeWalk(from: mode, missing: s.missing), before: nil, tries: 0)
        }
    }

    /// Codex has no key for this, only its /permissions list. Taps count right away; the list is used once
    /// you stop tapping, in the background, also while it works. Full Access waits a little
    /// longer, so tapping past it doesn't turn it on.
    private func nextCodexMode(_ id: String) {
        guard !demo, let s = sessions[id], let now = s.wanted ?? s.mode, let at = Codex.modes.firstIndex(of: now) else { return }
        sessions[id]?.wanted = Codex.modes[(at + 1) % Codex.modes.count]
        render()
        settle?.invalidate()
        settle = Timer.scheduledTimer(withTimeInterval: sessions[id]?.wanted == "Full Access" ? 1.5 : 0.6, repeats: false) { [weak self] _ in self?.setCodexMode(id) }
    }

    private func setCodexMode(_ id: String) {
        guard let s = sessions[id], let goal = s.wanted, !switching else { return }
        switching = true
        func finish(_ mode: String?) {
            switching = false
            if let mode { sessions[id]?.mode = mode; sessions[id]?.held = Date().addingTimeInterval(12) }
            // Tapped again in the meantime?
            if mode != nil, let w = sessions[id]?.wanted, w != goal { render(); if settle?.isValid != true { setCodexMode(id) }; return }
            sessions[id]?.wanted = nil
            render()
        }
        if goal == s.mode { return finish(goal) }
        func wait(_ tries: Int, _ ready: @escaping (Screen) -> Bool, _ go: @escaping (Screen?) -> Void) {
            screen(of: s.tty) { now in
                if let now, ready(now) { return go(now) }
                guard tries > 0 else { return go(nil) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { wait(tries - 1, ready, go) }
            }
        }
        let isList = { (x: Screen) in x.menu?.options.contains { $0.hasPrefix("Full Access") } == true }
        func choose(_ now: Screen?) {
            guard let menu = now?.menu else { return finish(nil) }
            let options = menu.options.map { $0.replacingOccurrences(of: " (current)", with: "") }
            guard let i = options.firstIndex(of: goal) else { Terminal.write("\u{1b}", to: s.tty); return finish(nil) }
            self.pick(i, from: menu, in: s.tty, retry: true) { ok in
                guard ok, goal == "Full Access" else { return finish(ok ? goal : nil) }
                // You already chose it by tapping, so accept Codex's own warning too. Only this exact one.
                wait(15, Codex.asksFullAccess) { now in
                    guard now != nil else { return finish(nil) }
                    // Tapped on to another mode in the meantime: cancel instead.
                    if let w = self.sessions[id]?.wanted, w != goal {
                        Terminal.write("\u{1b}[B", to: s.tty)
                        return wait(15, { !Codex.asksFullAccess($0) }) { _ in finish(s.mode ?? "") }
                    }
                    Terminal.write("", to: s.tty)
                    wait(15, { !Codex.asksFullAccess($0) }) { finish($0 == nil ? nil : goal) }
                }
            }
        }
        /// Codex takes a Return that comes right after text for part of a paste, so it's sent again on its own.
        func open(_ tries: Int) {
            wait(2, isList) { [weak self] now in
                if now != nil { return choose(now) }
                self?.screen(of: s.tty) { now in
                    let typed = now?.codexInput == "/permissions"
                    guard tries > 0 else { if typed { Terminal.write("\u{15}", to: s.tty) }; return finish(nil) }
                    if typed { Terminal.write("", to: s.tty) }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { open(tries - 1) }
                }
            }
        }
        // Also while it works. Only with an empty box, so a draft is never touched: until then the choice waits.
        wait(0, { isList($0) || ($0.menu == nil && ["", "Ask Codex to do anything"].contains($0.codexInput ?? "-")) }) { now in
            guard let now else { self.switching = false; return }       // tried again in findAgents
            if isList(now) { return choose(now) }
            Terminal.write("/permissions", to: s.tty)
            open(8)
        }
    }

    private func screen(of tty: String, _ done: @escaping (Screen?) -> Void) {
        Terminal.readAll { tabs in done(tabs.first { $0.tty == tty }.map { Screen(tty: tty, text: $0.text) }) }
    }

    /// Picks a choice in a tab that can stay in the background: arrows, then the Return that Terminal adds.
    private func pick(_ i: Int, from menu: Menu, in tty: String, retry: Bool = false, _ done: @escaping (Bool) -> Void) {
        let steps = i - (menu.focused ?? 0)
        Terminal.write(String(repeating: steps > 0 ? "\u{1b}[B" : "\u{1b}[A", count: abs(steps)), to: tty) { [weak self] sent in
            guard sent else { return done(false) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                self?.screen(of: tty) { now in
                    guard let left = now?.menu, left.options == menu.options else { return done(true) }
                    // Still there. If only the Return got lost, send it again. Never for an agent's own question:
                    // this could already be the next one, which you haven't seen.
                    if retry, left.focused == i { Terminal.write("", to: tty) { done($0) } } else { done(false) }
                }
            }
        }
    }

    private func step(_ id: String, _ tty: String, _ walk: ModeWalk, before: String?, tries: Int) {
        Terminal.read { [weak self] screen in
            guard let self else { return }
            // Stop if you went elsewhere, or a prompt came up: ⇧⇥ would answer it.
            guard Terminal.isFront, let screen, screen.tty == tty, screen.menu == nil, let mode = screen.mode,
                  self.sessions[id]?.phase.needsYou == false, tries < 12 else { return self.finishSwitch(id, screen?.mode, nil) }
            var walk = walk, before = before, tries = tries + 1
            if mode != before {
                guard walk.shouldPress(at: mode) else { return self.finishSwitch(id, mode, walk) }
                Terminal.press([Terminal.shiftTab])
                before = mode; tries = 0
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.step(id, tty, walk, before: before, tries: tries) }
        }
    }

    private func finishSwitch(_ id: String, _ mode: String?, _ walk: ModeWalk?) {
        switching = false
        if let mode { sessions[id]?.mode = mode }
        if let walk { sessions[id]?.missing = walk.missing }
        render()
        guard walk != nil, taps > 0 else { taps = 0; return }
        taps -= 1
        nextMode(id)
    }

    /// Picks a choice, moving from wherever the selection is right now.
    private func choose(_ s: Session, _ i: Int, stashed: Bool = false) {
        guard !demo, Date() >= armedAt, let options = s.menu?.options else { return }
        if !stashed, !(Terminal.isFront && s.tty == frontTTY) {
            screen(of: s.tty) { [weak self] now in
                guard let self, let menu = now?.menu, menu.options == options else { return }
                // In the background only when it's safe: Terminal sends arrows and Return in one go, and Claude Code
                // might take the Return before the arrows, which would pick the wrong answer. Also not over a draft.
                guard let at = menu.focused, at == i || s.agent == .codex, menu.question == s.menu?.question, menu.subject == s.menu?.subject
                else { return self.answer(s, i, options, stashed: false) }
                self.pick(i, from: menu, in: s.tty) { if $0 { self.answered(s) } }
            }
            return
        }
        answer(s, i, options, stashed: stashed)
    }

    private func answered(_ s: Session) {
        sessions[s.id]?.menu = nil
        if s.phase.needsYou { sessions[s.id]?.set(.thinking) } else { sessions[s.id]?.revision += 1 }
        render()
    }

    private func answer(_ s: Session, _ i: Int, _ options: [String], stashed: Bool) {
        reach(s) { [weak self] screen in
            guard let self, let now = screen.menu, now.options == options else { return }
            // Another prompt with the same choices isn't the one you answered.
            guard now.question == s.menu?.question, now.subject == s.menu?.subject else { return }
            guard let focused = now.focused else {
                // There's a draft in the box: put it aside like the prompt says, then answer.
                guard !stashed else { return }
                Terminal.press([Terminal.ctrlS])
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { self.answer(s, i, options, stashed: true) }
                return
            }
            let steps = i - focused
            Terminal.press(Array(repeating: steps > 0 ? Terminal.down : Terminal.up, count: abs(steps)) + [Terminal.enter])
            self.answered(s)
        }
    }

    /// Types an answer, and sends it only if the prompt then holds just that. A draft is never sent.
    private func say(_ text: String, _ s: Session) {
        guard !demo, Date() >= armedAt else { return }
        reach(s) { [weak self] screen in
            guard let self, screen.input != nil || screen.codexInput != nil, self.sessions[s.id]?.revision == s.revision else { return }
            self.answering = true
            Terminal.type(text)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                Terminal.read { [weak self] now in
                    self?.answering = false
                    if Terminal.isFront, now?.tty == s.tty, (now?.input ?? now?.codexInput) == text { Terminal.press([Terminal.enter]) }
                }
            }
        }
    }

    // MARK: - Menu bar

    private let onItem = NSMenuItem(title: "Show on Touch Bar", action: #selector(toggleOn), keyEquivalent: "")
    private let fullItem = NSMenuItem(title: "Use Full Touch Bar (hide Control Strip)", action: #selector(toggleFull), keyEquivalent: "")
    private let everyItem = NSMenuItem(title: "Show in Every App", action: #selector(toggleEvery), keyEquivalent: "")
    private let accessItem = NSMenuItem(title: "Allow Accessibility Access…", action: #selector(openAccess), keyEquivalent: "")
    private let infoItem = NSMenuItem(title: "", action: nil, keyEquivalent: "")

    private func setupMenu() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageLeading
        statusItem.button?.image = NSImage(systemSymbolName: "sparkle", accessibilityDescription: "Touch Bar Coding")
        let m = NSMenu(); m.delegate = self
        for i in [infoItem, accessItem, .separator(), onItem, everyItem, fullItem, .separator()] { i.target = i.action == nil ? nil : self; m.addItem(i) }
        m.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = m
    }
    func menuWillOpen(_ m: NSMenu) {
        infoItem.title = sessions.isEmpty ? "No sessions yet" : "\(sessions.count) session\(sessions.count == 1 ? "" : "s")"
        accessItem.isHidden = trusted
        everyItem.state = everywhere ? .on : .off
        onItem.state = enabled ? .on : .off
        fullItem.state = bar.full ? .on : .off
    }
    @objc private func toggleOn() { enabled.toggle(); UserDefaults.standard.set(enabled, forKey: "enabled"); render() }
    @objc private func toggleEvery() { everywhere.toggle(); UserDefaults.standard.set(everywhere, forKey: "everywhere"); render() }
    @objc private func toggleFull() { bar.full.toggle() }
    @objc private func openAccess() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
}

if CommandLine.arguments.contains("--animations") {
    print(Mascot.count)
    if let i = CommandLine.arguments.firstIndex(of: "--export"), CommandLine.arguments.count > i + 1 { Mascot.export(to: CommandLine.arguments[i + 1]); exit(0) }
    if let p = CommandLine.arguments.last, p.hasSuffix(".png"), let g = Mascot.gallery() {
        try? NSBitmapImageRep(cgImage: g).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: p))
    }
    exit(0)
}
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
