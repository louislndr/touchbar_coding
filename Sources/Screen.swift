import Foundation

/// A list of choices on screen, like a permission prompt.
struct Menu: Equatable {
    var options: [String]
    /// The selected one, or nil while the typing goes to the prompt box instead.
    var focused: Int?
    var question: String?
    /// The command it's about, when it's written above the choices.
    var subject: String?
}

/// What an agent currently shows in its Terminal tab, read from the visible text.
struct Screen: Equatable {
    var tty: String?
    var mode: String?
    /// The line with the spinner: "Incubating…" and "2m 40s · ↓ 8.5k tokens".
    var verb: String?, info: String?
    var menu: Menu?
    /// What's typed in the prompt box. Can also be Claude Code's gray suggestion.
    var input: String?
    /// Codex: what's in its box, and the line with its model.
    var codexInput: String?, model: String?, thread: String?
    /// The last thing it did, from its "•" or "⏺" lines.
    var activity: String?
    /// Changes when Codex writes something, but not when you type.
    var above = 0

    init(tty: String?, text: String) {
        self.tty = tty
        let lines = text.split(whereSeparator: \.isNewline).map(String.init).filter { $0.contains { $0 != " " && $0 != "\u{a0}" } }
        let tail = Array(lines.suffix(30))
        mode = Self.mode(tail.suffix(4))
        (verb, info) = Self.status(tail.suffix(14))
        input = Self.input(tail)
        if input == nil, let i = tail.lastIndex(where: { Self.match(#"^› \S"#, $0) != nil }), tail.count - i <= 4, Self.match(#"^› \d+\. "#, tail[i]) == nil {
            codexInput = Self.column(String(tail[i].dropFirst(2)))
            above = tail[..<i].hashValue
            // "GPT-6.1 Terra high · ~ · Fix the login"
            let foot = tail[(i + 1)...].first { $0.contains(" · ") }?.components(separatedBy: " · ").map { $0.trimmingCharacters(in: .whitespaces) } ?? []
            model = foot.first; thread = foot.count > 2 ? foot[2...].joined(separator: " · ") : nil
        }
        activity = Self.activity(tail)
        menu = Self.popup(tail).map { Self.menu($0, boxed: false, wide: 12) } ?? Self.menu(tail, boxed: input != nil)
    }

    /// Just the status line, for quick updates.
    static func quick(_ text: String) -> (verb: String?, info: String?) {
        status(text.suffix(6000).split(whereSeparator: \.isNewline).suffix(24).map(String.init).filter { $0.contains("(") }.suffix(14))
    }

    /// What it's doing, written like Claude Code does: "Bash(npm test)", "Read(main.swift)". Never what it says.
    private static func activity(_ lines: [String]) -> String? {
        for i in lines.indices.reversed() {
            if match(#"^\s?[›❯]\s+\S"#, lines[i]) != nil, i < lines.count - 6 { return nil }       // from before your last message
            guard let m = match(#"^\s?[•◦⏺]\s+(\S.*)$"#, lines[i]) else { continue }
            if m[1].hasPrefix("Explor") {
                let below = lines[(i + 1)...].prefix { match(#"^\s+(└\s*)?\S"#, $0) != nil }
                if let last = below.last, let a = action(last.replacingOccurrences(of: "└", with: "").trimmingCharacters(in: .whitespaces)) { return a }
            } else if let a = action(m[1]) { return a }
        }
        return nil
    }

    static func action(_ line: String) -> String? {
        let t = column(line)
        if match(#"^[A-Z]\w+\("#, t) != nil { return t }       // Claude Code's own
        for (words, name) in [("Ran|Running", "Bash"), ("Read|Reading", "Read"), ("Searched the web for|Searching the web for|Searched the web|Searching the web", "WebSearch"), ("Search|Searched|Searching", "Search"),
                              ("List|Listed|Listing", "List"), ("Edited|Editing", "Edit"), ("Added|Adding", "Write"), ("Deleted|Deleting", "Delete")] {
            guard let m = match("^(?:\(words))(?:\\s+(.+))?$", t) else { continue }
            let what = m[1].replacingOccurrences(of: #"\s*\([+]\d+ [-−]\d+\)$"#, with: "", options: .regularExpression)
            return what.isEmpty ? name : "\(name)(\(what))"
        }
        return t == "Updated Plan" ? "Update plan" : nil
    }

    /// "⏵⏵ auto mode on (shift+tab to cycle)"
    private static func mode(_ lines: ArraySlice<String>) -> String? {
        let names = ["manual": "default", "accept edits": "acceptEdits", "plan": "plan", "auto": "auto", "bypass permissions": "bypassPermissions", "don't ask": "dontAsk"]
        for l in lines.reversed() {
            if let m = match(#"^\s*[⏵⏸]+\s*([a-z' ]+?)(?: mode)? on\b"#, l) { return names[m[1]] }
        }
        return nil
    }

    /// "✽ Incubating… (2m 40s · ↓ 8.5k tokens)", or Codex's "• Working (12s • esc to interrupt)"
    private static func status(_ lines: ArraySlice<String>) -> (String?, String?) {
        for l in lines.reversed() {
            if l.hasPrefix("›") || l.hasPrefix("❯") { continue }
            if let m = match(#"^\s*[·✢✳✶✻✽*]\s+(\S[^()]*…)\s*(?:\((.*?)\))?"#, l) ?? match(#"^\s*[•◦]?\s*(\S[^()]*?)\s*\((\d+[hms][^()]*(?:esc|interrupt|stop)[^()]*)\)"#, l) {
                let keep = m[2].components(separatedBy: CharacterSet(charactersIn: "·•")).map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { match(#"^(\d+[hms]\b.*|[↑↓]?\s*[\d.,]+k? tokens)$"#, $0) != nil }
                return (m[1].hasSuffix("…") ? m[1] : m[1] + "…", keep.isEmpty ? nil : keep.joined(separator: " · "))
            }
        }
        return (nil, nil)
    }

    /// The "❯" line between the two rules.
    private static func input(_ lines: [String]) -> String? {
        for i in lines.indices.reversed() where i > 0 && i + 1 < lines.count {
            guard lines[i - 1].hasPrefix("────"), let m = match(#"^[❯>](?:[\s\x{a0}]+(.*))?$"#, lines[i]) else { continue }
            guard lines[(i + 1)...].prefix(8).contains(where: { $0.hasPrefix("────") }) else { continue }
            return column(m[1])
        }
        return nil
    }

    /// Choices with "❯" or "›" on the selected one, numbered or not, followed by a hint about keys.
    /// The box you type in can stay visible below them.
    /// Codex draws its lists over the middle of the conversation, so there can be other text to the left:
    /// "haven't run › 1. Yes, continue anyway". Gives just the list, up to its "enter select · esc back".
    private static func popup(_ all: [String]) -> [String]? {
        for i in all.indices.reversed() {
            guard let r = all[i].range(of: "enter select · esc ") else { continue }
            let left = max(0, all[i].distance(from: all[i].startIndex, to: r.lowerBound) - 2)
            return all[...i].map { String($0.dropFirst(left)) }.filter { $0.contains { $0 != " " } }
        }
        return nil
    }

    private static func menu(_ all: [String], boxed: Bool, wide: Int = 3) -> Menu? {
        let numbered = #"^[\s│]*[❯›]?\s*(\d{1,2})[.)]\s+(\S.*)$"#
        var lines = all
        if boxed {
            guard let bottom = all.lastIndex(where: { $0.hasPrefix("────") }), let top = all[..<bottom].lastIndex(where: { $0.hasPrefix("────") }) else { return nil }
            // It has to be right above the box, not further up in the conversation.
            guard let last = all[..<top].lastIndex(where: { match(numbered, $0) != nil }), top - last <= 6 else { return nil }
            if all[last..<top].contains(where: { $0.contains("your message to answer") }) {
                var found: [String] = [], want = Int(match(numbered, all[last])![1])!, at = last
                while want > 0, at >= 0 {
                    if let m = match(numbered, all[at]), Int(m[1]) == want { found.insert(option(m[2]), at: 0); want -= 1 }
                    at -= 1
                }
                return want == 0 && found.count > 1 ? Menu(options: found, focused: nil, question: question(all[...max(0, at)])) : nil
            }
            guard let f = all[..<top].lastIndex(where: { match(#"^[\s│]*[❯›]\s+\d{1,2}[.)]\s"#, $0) != nil }), top - f <= 14 else { return nil }
            lines = all.enumerated().filter { !(top...bottom).contains($0.offset) }.map(\.element)
        }
        guard let f = lines.lastIndex(where: { match(#"^[\s│]*[❯›]\s+\S"#, $0) != nil }) else { return nil }
        let hint = #"(?i)\b(enter|return) select\b|\besc (back|cancel)\b|\b(esc|enter|return)\b.{0,12}\bto (cancel|confirm|select|exit|continue|go back|deny|reject|submit)"#
        guard lines[f...].dropFirst().prefix(14).contains(where: { match(hint, $0) != nil }) else { return nil }
        if let first = match(numbered, lines[f]), let n = Int(first[1]) {
            // Descriptions sit between the numbers, so follow 1, 2, 3… in both directions.
            var found = [n: first[2]], next = n + 1, prev = n - 1
            for l in lines[(f + 1)...] { if let m = match(numbered, l), Int(m[1]) == next { found[next] = m[2]; next += 1 } }
            var top = f
            for i in lines[..<f].indices.reversed() { if let m = match(numbered, lines[i]), Int(m[1]) == prev { found[prev] = m[2]; prev -= 1; top = i } }
            guard prev == 0, found.count > 1 else { return nil }
            return Menu(options: (1..<next).map { option(found[$0]!) }, focused: n - 1, question: question(lines[..<top], wide), subject: subject(lines[..<top]))
        }
        // No numbers: the lines right around it that start in the same column.
        func start(_ l: String) -> Int? { match(#"^([\s│]*(?:[❯›]\s+)?)\S"#, l).map { $0[1].count } }
        guard let col = start(lines[f]) else { return nil }
        let same = { (l: String) in start(l) == col && match(hint, l) == nil }
        var a = f, b = f
        while a > 0, same(lines[a - 1]), !lines[a - 1].hasSuffix(":"), !lines[a - 1].hasSuffix("?") { a -= 1 }
        while b + 1 < lines.count, same(lines[b + 1]) { b += 1 }
        guard b > a, b - a < 8 else { return nil }
        return Menu(options: lines[a...b].map { column(String($0.dropFirst(col))) }, focused: f - a, question: question(lines[..<a], wide))
    }

    private static func question(_ above: ArraySlice<String>, _ wide: Int = 3) -> String? {
        let near = above.suffix(wide).last { column($0).hasSuffix("?") }
        return (near ?? above.suffix(14).last { column($0).hasPrefix("Would you like") }).map(column)
    }

    private static func subject(_ above: ArraySlice<String>) -> String? {
        above.suffix(12).last { column($0).hasPrefix("$ ") }.map(column)
    }

    /// A choice without its description, which starts after two spaces.
    private static func option(_ s: String) -> String {
        (s.components(separatedBy: "  ").first ?? s).trimmingCharacters(in: CharacterSet(charactersIn: " │\u{a0}\t"))
    }

    /// Drops anything drawn further right on the same line, like a frame.
    private static func column(_ s: String) -> String {
        (s.components(separatedBy: "    ").first ?? s).trimmingCharacters(in: CharacterSet(charactersIn: " │\u{a0}\t"))
    }

    private static func match(_ pattern: String, _ s: String) -> [String]? {
        lock.lock()
        let known = cache[pattern] ?? (try? NSRegularExpression(pattern: pattern))
        cache[pattern] = known
        lock.unlock()
        guard let re = known else { return nil }
        let ns = s as NSString
        guard let m = re.firstMatch(in: s, range: NSRange(location: 0, length: ns.length)) else { return nil }
        return (0..<max(3, m.numberOfRanges)).map { $0 < m.numberOfRanges && m.range(at: $0).location != NSNotFound ? ns.substring(with: m.range(at: $0)) : "" }
    }
    private static var cache: [String: NSRegularExpression] = [:]
    private static let lock = NSLock()
}
