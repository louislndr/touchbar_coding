import Foundation

/// Codex doesn't show its permission mode or usage on screen, but it writes both in its session files.
/// Only used on `Terminal.queue`.
enum Codex {
    /// From least to most allowed, with the names of its /permissions list.
    static let modes = ["Read Only", "Ask for approval", "Approve for me", "Full Access"]

    /// `doing`: the last command since you asked something. `folder`: where it works.
    struct Info { var mode: String?, limits: [String: [Double]] = [:], doing: String?, folder: String?, ask: String? }
    private struct File { let url: URL, changed: Date, begun: Date }
    private static var cache: [URL: (changed: Date, info: Info)] = [:], folders: [URL: String] = [:]

    /// What's known about each running Codex, by terminal, and the newest limits.
    static func read(_ agents: [(tty: String, path: String, start: Date, title: String?)]) -> (infos: [String: Info], limits: [String: [Double]]) {
        let files = recent()
        var infos: [String: Info] = [:]
        let titles = titles()
        for path in Set(agents.map(\.path)) {
            let mine = files.filter { folder($0.url) == path }
            let found = match(agents.filter { $0.path == path }.map { ($0.tty, $0.start, $0.title) }, mine.map { f in
                (f.begun, f.changed, titles[String(f.url.deletingPathExtension().lastPathComponent.suffix(36))])
            })
            for (tty, n) in found { infos[tty] = info(mine[n]) }
        }
        return (infos, files.prefix(4).lazy.map { info($0).limits }.first { !$0.isEmpty } ?? [:])
    }

    /// Which file (newest first) belongs to which terminal. A file is only written once you ask something, so the
    /// order they appear in says nothing: the title on screen does, or else the time in the file's name, which is
    /// when that Codex was opened. Unsure means none, never another one's.
    static func match(_ agents: [(tty: String, start: Date, title: String?)], _ files: [(begun: Date, changed: Date, title: String?)]) -> [String: Int] {
        var out: [String: Int] = [:]
        func free(_ n: Int) -> Bool { !out.values.contains(n) }
        for a in agents {
            guard let t = a.title, !t.isEmpty, agents.filter({ $0.title == t }).count == 1 else { continue }
            let same = files.indices.filter { n in
                guard let name = files[n].title, files[n].changed >= a.start else { return false }
                return name == t || t.hasSuffix("…") && t.count > 8 && name.hasPrefix(t.dropLast())
            }
            if same.count == 1, free(same[0]) { out[a.tty] = same[0] }
        }
        for n in files.indices where free(n) {
            // The name has whole seconds.
            guard let a = agents.filter({ $0.start <= files[n].begun.addingTimeInterval(1) }).max(by: { $0.start < $1.start }),
                  out[a.tty] == nil, files[n].begun.timeIntervalSince(a.start) < 30 else { continue }
            out[a.tty] = n
        }
        if agents.count == 1, out.isEmpty, let n = files.indices.first(where: { files[$0].changed >= agents[0].start }) { out[agents[0].tty] = n }
        return out
    }

    /// The name Codex gave each conversation.
    private static func titles() -> [String: String] {
        let text = (try? String(contentsOfFile: NSHomeDirectory() + "/.codex/session_index.jsonl", encoding: .utf8)) ?? ""
        var out: [String: String] = [:]
        for l in text.split(separator: "\n").suffix(100) {
            if let j = (try? JSONSerialization.jsonObject(with: Data(l.utf8))) as? [String: Any], let id = j["id"] as? String { out[id] = j["thread_name"] as? String }
        }
        return out
    }

    private static let stamp: DateFormatter = {
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd'T'HH-mm-ss"
        return f
    }()

    /// The last session files, newest first.
    private static func recent() -> [File] {
        let fm = FileManager.default, root = fm.homeDirectoryForCurrentUser.appendingPathComponent(".codex/sessions")
        func last(_ u: URL, _ n: Int) -> [URL] {
            ((try? fm.contentsOfDirectory(at: u, includingPropertiesForKeys: nil)) ?? []).filter { !$0.lastPathComponent.hasPrefix(".") }.sorted { $0.path > $1.path }.prefix(n).map { $0 }
        }
        let days = last(root, 2).flatMap { last($0, 2) }.flatMap { last($0, 7) }.prefix(7)
        return days.flatMap { last($0, 40) }.compactMap { u in
            guard u.pathExtension == "jsonl", let v = try? URL(fileURLWithPath: u.path).resourceValues(forKeys: [.contentModificationDateKey, .creationDateKey]),
                  let m = v.contentModificationDate else { return nil }
            return File(url: u, changed: m, begun: stamp.date(from: String(u.lastPathComponent.dropFirst(8).prefix(19))) ?? v.creationDate ?? m)
        }.sorted { $0.changed > $1.changed }.prefix(12).map { $0 }
    }

    private static func folder(_ u: URL) -> String {
        if let f = folders[u] { return f }
        guard let h = try? FileHandle(forReadingFrom: u), let d = try? h.read(upToCount: 200_000), let line = d.split(separator: 10, maxSplits: 1).first,
              let j = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any], let p = j["payload"] as? [String: Any] else { return "" }
        let f = p["cwd"] as? String ?? ""
        folders[u] = f
        return f
    }

    private static func info(_ f: File) -> Info {
        if let c = cache[f.url], c.changed == f.changed { return c.info }
        var out = cache[f.url]?.info ?? Info()
        if let h = try? FileHandle(forReadingFrom: f.url), let end = try? h.seekToEnd() {
            // The end is enough, except the first time.
            let size: UInt64 = cache[f.url] == nil ? 4_000_000 : 150_000
            try? h.seek(toOffset: end > size ? end - size : 0)
            parse(String(decoding: h.readDataToEndOfFile(), as: UTF8.self), &out)
        }
        cache[f.url] = (f.changed, out)
        return out
    }

    static func parse(_ text: String, _ out: inout Info) {
        var mode: String?, limits: [String: [Double]]?
        for l in text.split(separator: "\n").reversed() where mode == nil || limits == nil {
            let settings = l.contains("\"turn_context\"") || l.contains("\"thread_settings_applied\"")
            guard settings || l.contains("\"rate_limits\":{"), let p = ((try? JSONSerialization.jsonObject(with: Data(l.utf8))) as? [String: Any])?["payload"] as? [String: Any] else { continue }
            if mode == nil, settings { mode = name(p["thread_settings"] as? [String: Any] ?? p) }
            if limits == nil, let r = p["rate_limits"] as? [String: Any] {
                var found: [String: [Double]] = [:]
                for (k, w) in [("5h", r["primary"]), ("7d", r["secondary"])] {
                    if let w = w as? [String: Any], let used = w["used_percent"] as? Double, let resets = w["resets_at"] as? Double { found[k] = [used, resets] }
                }
                if !found.isEmpty { limits = found }
            }
        }
        var doing: String?, folder: String?, ask: String?, asked = false
        for l in text.split(separator: "\n").reversed() where l.contains("\"response_item\"") && l.utf8.count < 60_000 {
            if ask != nil && folder != nil { break }
            guard let p = ((try? JSONSerialization.jsonObject(with: Data(l.utf8))) as? [String: Any])?["payload"] as? [String: Any] else { continue }
            if p["type"] as? String == "message" {
                let t = ((p["content"] as? [[String: Any]])?.compactMap { $0["text"] as? String }.last ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                if p["role"] as? String == "user", !t.hasPrefix("<"), !t.hasPrefix("#") { asked = true; if ask == nil { ask = Session.request(t) } }
            } else if let c = (p["input"] ?? p["arguments"]) as? String {
                if folder == nil, let r = c.range(of: #"workdir\\?"?\s*:\s*\\?"[^"\\]+"#, options: .regularExpression) {
                    let path = String(c[r].drop { $0 != "/" })
                    if !path.isEmpty, path != NSHomeDirectory() { folder = Agents.project(path) ?? (path as NSString).lastPathComponent }
                }
                guard !asked, doing == nil, let r = c.range(of: #"cmd\\?"?\s*:\s*\\?"((?:[^"\\]|\\.)*)"#, options: .regularExpression) else { continue }
                doing = first(c[r].replacingOccurrences(of: #"^cmd\\?"?\s*:\s*\\?""#, with: "", options: .regularExpression).replacingOccurrences(of: "\\\"", with: "\""))
            }
        }
        out.doing = doing
        if let folder { out.folder = folder }
        if let ask { out.ask = ask }
        if let mode { out.mode = mode }
        if let limits { out.limits = limits }
    }

    /// The /permissions list, or the question that comes after Full Access.
    static func isModeList(_ m: Menu) -> Bool {
        m.question == "Enable full access?" || m.options.first == "Yes, continue anyway" || m.options.contains { $0.hasPrefix("Full Access") }
    }

    static func asksFullAccess(_ s: Screen) -> Bool {
        s.menu?.question == "Enable full access?" && s.menu?.focused == 0 && s.menu?.options.first == "Yes, continue anyway"
    }

    private static func first(_ t: String) -> String? {
        let line = t.components(separatedBy: .newlines).first { $0.contains(where: \.isLetter) && !$0.hasPrefix("```") } ?? ""
        let clean = line.replacingOccurrences(of: #"^[#>\s*-]+|\*\*|`"#, with: "", options: .regularExpression)
        return clean.isEmpty ? nil : String(clean.prefix(160))
    }

    private static func name(_ s: [String: Any]) -> String? {
        let id = (s["active_permission_profile"] as? [String: Any])?["id"] as? String ?? (s["sandbox_policy"] as? [String: Any])?["type"] as? String ?? ""
        if id.contains("read-only") { return modes[0] }
        if id.contains("full-access") { return modes[3] }
        if id.contains("workspace") { return (s["approvals_reviewer"] as? String) == "auto_review" ? modes[2] : modes[1] }
        return nil
    }
}
