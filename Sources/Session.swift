import Foundation

enum Phase: Equatable {
    case ready, thinking, compacting
    case tool(name: String, text: String)
    case permission(tool: String, target: String, risky: Bool, long: Bool)
    case question(String, options: [String])
    case plan
    case done(seconds: Int, background: Int)
    /// Finished with a yes-or-no question.
    case reply(String)
    case stopped, failed

    var isWorking: Bool {
        switch self { case .thinking, .compacting, .tool: return true; default: return false }
    }
    var isReply: Bool { if case .reply = self { return true }; return false }
    var needsYou: Bool {
        switch self { case .permission, .question, .plan: return true; default: return false }
    }
}

/// One Claude Code session, updated from hook events.
struct Session {
    /// Its terminal tab, so the same conversation open in two tabs is two agents.
    let id: String
    /// Claude Code's own number for the conversation.
    var conversation = ""
    /// Subagents that are running, and when each was last heard from.
    var helpers: [String: Date] = [:]
    var helping: Int { helpers.values.filter { Date().timeIntervalSince($0) < 600 }.count }
    var agent = Agent.claude
    var tty = ""
    /// When it was opened, which is its place on the bar.
    var opened = Date()
    var pid: Int32 = 0
    var project = ""
    /// Started in the home folder: the project it works in, from where it goes or the files it opens.
    var work: String?
    /// What the tab's title says it's about. Used as the name when the folder says nothing.
    var topic: String?
    var name: String { project.isEmpty || project == NSUserName() ? (agent == .codex ? file?.folder ?? "Codex" : work ?? "Claude") : project }
    /// Found by its process, without any event from it yet: then the screen alone says what it's doing.
    var found: Bool { id.hasPrefix("found-") }
    var above = 0       // see Screen.above
    var model: String?, activity: String?, file: Codex.Info?
    /// Codex: the mode you tapped to, until it's on, and how long to trust that over its file.
    var wanted: String?, held = Date.distantPast
    var gone = 0, quiet: Date?
    var mode: String?
    /// Modes that ⇧⇥ doesn't offer in this session.
    var missing = Set<String>()
    /// This turn: files changed, commands run, and how the answer starts.
    var files = Set<String>(), commands = 0, said: String?
    /// What you last asked it for, and its last step since then.
    var ask: String?, step: String?
    /// Read from the screen while the tab is in front.
    var verb: String?, info: String?, menu: Menu?
    var toolStart = Date()
    var waiting: Bool { if case .reply = phase { return true }; return phase.needsYou || menu?.question != nil }      // not for lists you opened yourself, like /model
    var phase: Phase = .ready
    var turnStart = Date()
    /// Bumped on every phase change, so a tap can tell whether it's still about the same prompt.
    var revision = 0

    mutating func set(_ p: Phase) { if p != phase { phase = p; revision += 1 } }

    mutating func apply(_ j: [String: Any]) {
        let s = { (k: String) in j[k] as? String }
        if let t = s("tty") { tty = t }
        if s("by") == "codex" { agent = .codex }
        if let p = j["pid"] as? Int { pid = Int32(p) }
        if let c = s("cwd"), project.isEmpty { project = Agents.project(c) ?? (c as NSString).lastPathComponent }
        if agent == .claude, let m = s("mode") { mode = m }      // Codex: see Codex.swift
        let tool = s("tool") ?? "", target = s("target") ?? "", sub = j["agent"] as? Bool ?? false
        if agent == .claude, !sub {
            if let c = s("cwd"), let p = Agents.project(c) { work = p }
            else if work == nil, target.hasPrefix("/") || target.hasPrefix("~/") { work = Agents.project(target) }
            else if work == nil, let r = target.range(of: #"(?<=\bcd )["']?[~/][^\s"';&]+"#, options: .regularExpression) { work = Agents.project(target[r].trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))) }
        }

        if let a = s("aid") { helpers[a] = s("e") == "SubagentStop" ? nil : Date() }
        else if s("e") == "Stop", j["bg"] as? Int ?? 0 == 0 { helpers = [:] }      // nothing left in the background

        if s("e") == "PostToolUse" {
            if ["Edit", "MultiEdit", "NotebookEdit", "Write", "apply_patch"].contains(tool), !target.isEmpty { files.formUnion(target.components(separatedBy: ", ")) }
            if tool == "Bash" { commands += 1 }
        }
        if s("e") == "Stop", !sub { said = s("said") }

        // Subagents work in the background of the same session: only their prompts matter here.
        if sub, ["PreToolUse", "PostToolUse", "PostToolUseFailure"].contains(s("e")), !phase.needsYou { return }

        switch s("e") {
        case "SessionStart": if !phase.isWorking { set(.ready) }   // also fires after compaction
        case "UserPromptSubmit": turnStart = Date(); verb = nil; info = nil; files = []; commands = 0; said = nil; step = nil; if let a = s("ask").flatMap(Self.request) { ask = a }; set(.thinking)
        case "PreToolUse":
            if tool == "AskUserQuestion" { set(.question(s("q") ?? "Claude has a question", options: j["opts"] as? [String] ?? [])) }
            else if !phase.needsYou { toolStart = Date(); step = Self.describe(tool, target, s("desc")); set(.tool(name: tool, text: step!)) }
        case "PermissionRequest":
            if tool == "AskUserQuestion" { break }
            else if tool == "ExitPlanMode" { set(.plan) }
            else { set(.permission(tool: tool, target: target.isEmpty ? (s("desc") ?? "") : target,
                                   risky: j["risky"] as? Bool ?? false, long: j["long"] as? Bool ?? false)) }
        case "PostToolUse", "PostToolUseFailure":
            // A parallel tool finishing must not hide a prompt that's still waiting.
            switch phase {
            case .permission(let t, let x, _, _): if t == tool && (x == target || target.isEmpty) { set(.thinking) }
            case .question: if tool == "AskUserQuestion" { set(.thinking) }
            case .plan: if tool == "ExitPlanMode" { set(.thinking) }
            default: set(.thinking)
            }
        case "Notification":
            if s("ntype") == "permission_prompt", !phase.needsYou { set(.permission(tool: "", target: "See the terminal", risky: false, long: false)) }
        case "PreCompact": set(.compacting)
        case "PostCompact": set(.thinking)
        case "Stop": if sub { break } else if let q = s("reply") { set(.reply(q)) } else { set(.done(seconds: Int(Date().timeIntervalSince(turnStart)), background: j["bg"] as? Int ?? 0)) }
        case "StopFailure": if !sub { set(.failed) }
        case "Interrupt": set(.stopped)
        default: break
        }
    }

    /// "3 files changed, 2 commands"
    var summary: String {
        [(files.count, "file", " changed"), (commands, "command", "")].filter { $0.0 > 0 }.map { "\($0.0) \($0.1)\($0.0 == 1 ? "" : "s")\($0.2)" }.joined(separator: ", ")
    }

    /// The kind of work, for the mascot.
    var kind: String {
        if phase == .compacting { return "compact" }
        if found, phase.isWorking, let a = activity ?? file?.doing {
            for (p, k) in [("Edit|Update|Write|Added|apply", "Edit"), ("Read|cat |sed ", "Read"), ("Search|Grep|List|Glob|rg |ls ", "Grep"), ("Web|Fetch|curl", "WebSearch"), ("tests?\\b|lint", "test"), ("build|install", "build"), ("git ", "git"), ("Ran|Running|Bash", "Bash")]
            where a.range(of: "\\b(\(p))", options: [.regularExpression, .caseInsensitive]) != nil { return k }
        }
        guard case .tool(let name, let text) = phase else { return "" }
        guard name == "Bash" else { return name }
        func has(_ p: String) -> Bool { text.range(of: "\\b(\(p))", options: [.regularExpression, .caseInsensitive]) != nil }
        return has("tests?\\b|testing\\b|lint") ? "test" : has("build|install|compile") ? "build" : has("git\\b|commit|push\\b") ? "git" : name
    }

    /// The kind of work in one word.
    var doingWord: String {
        var text = activity ?? file?.doing ?? ""
        if case .tool(_, let t) = phase { text = t }
        func has(_ p: String) -> Bool { text.range(of: "\\b(\(p))\\b", options: [.regularExpression, .caseInsensitive]) != nil }
        switch kind {
        case "compact": return "Compacting"
        case "Edit", "MultiEdit", "NotebookEdit", "Write", "apply_patch": return "Editing"
        case "Read": return "Reading"
        case "Grep", "Glob": return "Searching"
        case "WebSearch", "WebFetch": return "Browsing"
        case "test": return "Testing"
        case "build": return has("install") ? "Installing" : "Building"
        case "git": return has("push") ? "Pushing" : has("commit") ? "Committing" : has("pull|fetch") ? "Pulling" : "Using git"
        case "Bash", "PowerShell": return "Running"
        case "Agent", "Task": return "Delegating"
        case "": return "Thinking"
        default: return "Working"
        }
    }

    /// The point of a request: its first real sentence without the "ok can u pls". Nil for a "yo" or "ok so?".
    static func request(_ text: String) -> String? {
        if text.hasPrefix("<") || text.hasPrefix("/") { return nil }
        let lead = #"^(ok|okay|alright|yo|hey|hi|so|and|also|now|then|but|pls|please|just|js|like|can (u|you)|could (u|you)|i want (u |you )?(to )?|i wanna|i need (u |you )?to|make sure( that)?|go ahead and|the|a|an)\b[ ,]*"#
        for part in text.replacingOccurrences(of: #"\[Image #\d+\]"#, with: "", options: .regularExpression).components(separatedBy: .newlines).flatMap({ $0.replacingOccurrences(of: #"([.!?])\s+"#, with: "$1\n", options: .regularExpression).components(separatedBy: "\n") }) {
            var s = part.trimmingCharacters(in: .whitespaces)
            while let r = s.range(of: lead, options: [.regularExpression, .caseInsensitive]), !r.isEmpty { s.removeSubrange(r) }
            s = s.replacingOccurrences(of: #"[ ,]*\b(pls|please|thanks|thx|tho)?[ .!,]*$"#, with: "", options: [.regularExpression, .caseInsensitive])
            if s.split(separator: " ").count >= 3 { return s.prefix(1).uppercased() + s.dropFirst().prefix(200) }
        }
        return nil
    }

    /// "cat Sources/main.swift | head" is about main.swift, and a search about what it looks for.
    static func about(_ step: String) -> String {
        var s = step
        if let r = s.range(of: #"^\w+\("#, options: .regularExpression), s.hasSuffix(")") { s = String(s[r.upperBound...].dropLast()) }
        s = s.replacingOccurrences(of: #"^((cd \S+|pwd)\s*(&&|;)\s*)+"#, with: "", options: .regularExpression)
        let words = s.split(separator: " ").map(String.init)
        guard let first = words.first, words.count > 1 else { return (s.contains("/") && !s.contains("://")) ? (s as NSString).lastPathComponent : s }
        if ["cat", "sed", "head", "tail", "nl", "less", "wc", "ls"].contains(first),
           let f = words.dropFirst().first(where: { !"-'\"|".contains($0.first!) && ($0.contains(".") || $0.contains("/")) }) { return (f as NSString).lastPathComponent }
        if ["rg", "grep"].contains(first) {
            if let r = s.range(of: #"(?<=["'])[^"']+(?=["'])"#, options: .regularExpression) { return String(s[r]) }
            if let w = words.dropFirst().first(where: { !$0.hasPrefix("-") }) { return w }
        }
        return s
    }

    /// The words that fit, without a cut-off one or a loose "the" at the end.
    static func fit(_ s: String, _ n: Int) -> String {
        guard s.count > n else { return s }
        var words = s.prefix(n + 1).split(separator: " ", omittingEmptySubsequences: true)
        if s[s.index(s.startIndex, offsetBy: n)] != " ", !words.isEmpty { words.removeLast() }
        while let l = words.last, words.count > 1, ["a", "an", "the", "and", "or", "of", "to", "in", "on", "for", "with", "from", "its", "your", "my", "me", "at", "by", "as", "&&", "|", "·", "-"].contains(l.lowercased()) { words.removeLast() }
        // One long word, like a file name: keep both ends.
        guard !words.isEmpty, words.joined(separator: " ").count * 3 > n else { return s.prefix(n - n / 2 - 1) + "…" + s.suffix(n / 2) }
        return words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: ",;:"))
    }

    /// What a tool call is doing, in a few plain words.
    static func describe(_ tool: String, _ target: String, _ desc: String?) -> String {
        if ["Bash", "PowerShell", "Agent", "Task"].contains(tool), let desc, !desc.isEmpty { return desc }
        let parts = tool.components(separatedBy: "__")
        let name = tool == "apply_patch" ? "Edit" : parts.count >= 3 ? "\(parts[1]) - \(parts[2...].joined(separator: "__"))" : tool
        let isFile = ["Read", "Edit", "MultiEdit", "NotebookEdit", "Write", "apply_patch"].contains(tool)
        let arg = isFile ? (target as NSString).lastPathComponent : target.isEmpty ? desc ?? "" : target
        return arg.isEmpty ? name : "\(name)(\(arg))"
    }
}
