// claudebar-hook: run by Claude Code or Codex on each event. Sends a short summary to ClaudeBar over a
// local socket and always exits 0, so it can never block or change what they do.
import Darwin
import Foundation

let input = FileHandle.standardInput.readDataToEndOfFile()
guard let j = (try? JSONSerialization.jsonObject(with: input)) as? [String: Any] else { exit(0) }
let isCodex = CommandLine.arguments.contains("codex")
let isStatus = CommandLine.arguments.contains("status")
guard isStatus || j["hook_event_name"] != nil else { exit(0) }

/// Codex writes its limits in the session file. Only the end of it is read.
func codexLimits(_ path: String) -> [String: Any]? {
    guard let f = FileHandle(forReadingAtPath: path), let end = try? f.seekToEnd() else { return nil }
    try? f.seek(toOffset: end > 200_000 ? end - 200_000 : 0)
    let lines = String(decoding: f.readDataToEndOfFile(), as: UTF8.self).split(separator: "\n")
    guard let l = lines.last(where: { $0.contains("\"rate_limits\":{") }), let d = (try? JSONSerialization.jsonObject(with: Data(l.utf8))) as? [String: Any],
          let r = (d["payload"] as? [String: Any])?["rate_limits"] as? [String: Any] else { return nil }
    return limits(r["primary"], r["secondary"], "used_percent")
}

/// Used percentage and reset time of the 5-hour and weekly limits.
func limits(_ five: Any?, _ week: Any?, _ key: String) -> [String: Any] {
    var out: [String: Any] = [:]
    for (name, w) in [("5h", five), ("7d", week)] {
        if let w = w as? [String: Any], let used = w[key] as? Double, let resets = w["resets_at"] as? Double { out[name] = [used, resets] }
    }
    return out
}

func cut(_ s: String?, _ n: Int) -> String? {
    guard let s else { return nil }
    let one = s.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    return one.count > n ? String(one.prefix(n - 1)) + "…" : one
}

/// The terminal tab and the process this event came from: the nearest parent that has a terminal.
func owner() -> (tty: String, pid: Int32)? {
    var pid = getppid()
    for _ in 0..<8 where pid > 1 {
        var info = kinfo_proc(); var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        let dev = info.kp_eproc.e_tdev
        if dev != -1, let name = devname(dev, S_IFCHR) { return (String(cString: name), pid) }
        pid = info.kp_eproc.e_ppid
    }
    return nil
}

var out: [String: Any] = [:]
out["sid"] = j["session_id"]
out["by"] = isCodex ? "codex" : "claude"
if let o = owner() { out["tty"] = o.tty; out["pid"] = Int(o.pid) }

if isStatus {
    out["e"] = "Status"
    out["cwd"] = cut((j["workspace"] as? [String: Any])?["project_dir"] as? String ?? j["cwd"] as? String, 200)
    if let r = j["rate_limits"] as? [String: Any] { out["limits"] = limits(r["five_hour"], r["seven_day"], "used_percentage") }
} else {
    out["e"] = j["hook_event_name"]
    if isCodex, ["Stop", "UserPromptSubmit"].contains(j["hook_event_name"] as? String), let p = j["transcript_path"] as? String { out["limits"] = codexLimits(p) }
    out["cwd"] = cut(j["cwd"] as? String, 200)
    out["mode"] = j["permission_mode"]
    out["agent"] = j["agent_id"] != nil
    out["aid"] = cut(j["agent_id"] as? String, 80)
    if j["hook_event_name"] as? String == "UserPromptSubmit" { out["ask"] = cut(j["prompt"] as? String, 400) }
    out["ntype"] = j["notification_type"]
    out["bg"] = (j["background_tasks"] as? [Any])?.count
    // The first line of the answer, without Markdown.
    if let first = (j["last_assistant_message"] as? String)?.components(separatedBy: .newlines).first(where: { $0.contains(where: \.isLetter) && !$0.hasPrefix("```") }) {
        out["said"] = cut(first.replacingOccurrences(of: #"^[#>\s*-]+|\*\*|`"#, with: "", options: .regularExpression), 160)
    }
    if let last = (j["last_assistant_message"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), last.hasSuffix("?") || last.hasSuffix("?**") {
        let line = last.components(separatedBy: .newlines).last ?? ""
        let q = (line.range(of: #"[^.!?:]+\?\**$"#, options: .regularExpression).map { String(line[$0]) } ?? line).trimmingCharacters(in: CharacterSet(charactersIn: " *_"))
        let yesNo = #"(?i)^((so|and|also|then|ok|okay),? )?(do|does|did|is|are|was|were|can|could|should|shall|would|will|want|ready|ok|okay|sound|have|has|may)\b"#
        // "A or B?" can't be answered with yes.
        if q.range(of: yesNo, options: .regularExpression) != nil, q.range(of: #"(?i)\bor\b"#, options: .regularExpression) == nil { out["reply"] = cut(q, 140) }
    }
    if let tool = j["tool_name"] as? String {
        out["tool"] = cut(tool, 80)
        let i = j["tool_input"] as? [String: Any] ?? [:]
        let s = { (k: String) in i[k] as? String }
        // Codex edits arrive as a patch: show the files it touches.
        var files: String?
        if tool == "apply_patch", let c = s("command"), let re = try? NSRegularExpression(pattern: #"\*\*\* (?:Update|Add|Delete) File: (.+)"#) {
            let ns = c as NSString
            files = re.matches(in: c, range: NSRange(location: 0, length: ns.length)).map { (ns.substring(with: $0.range(at: 1)) as NSString).lastPathComponent }.joined(separator: ", ")
        }
        let target = files ?? s("command") ?? s("file_path") ?? s("notebook_path") ?? s("url") ?? s("pattern") ?? s("query")
        out["target"] = cut(target, 260)
        out["long"] = (target?.count ?? 0) > 260
        out["desc"] = cut(s("description"), 90)
        if tool != "apply_patch", let c = s("command") {
            // Checked on the whole command, since only the start of a long one is shown.
            let risky = #"\brm\s+-\w*[rf]|\bsudo\b|--force\b|\bpush\b.*\s-f\b|reset\s+--hard|\bclean\s+-\w*f|\bdd\s+if=|\bmkfs|\bchmod\s+-R|\|\s*(ba|z)?sh\b|\bDROP\s+(TABLE|DATABASE)"#
            out["risky"] = c.range(of: risky, options: [.regularExpression, .caseInsensitive]) != nil
        }
        if tool == "AskUserQuestion", let qs = i["questions"] as? [[String: Any]], let q = qs.first {
            out["q"] = cut(q["question"] as? String, 120)
            let opts = (q["options"] as? [[String: Any]] ?? []).compactMap { cut($0["label"] as? String, 40) }
            if qs.count == 1, q["multiSelect"] as? Bool != true, opts.count <= 4 { out["opts"] = opts }
        }
    }
}

let path = ProcessInfo.processInfo.environment["CLAUDEBAR_SOCK"]
    ?? NSHomeDirectory() + "/Library/Application Support/ClaudeBar/bar.sock"
guard let data = try? JSONSerialization.data(withJSONObject: out) else { exit(0) }
let fd = socket(AF_UNIX, SOCK_DGRAM, 0)
var addr = sockaddr_un(); addr.sun_family = sa_family_t(AF_UNIX)
guard path.utf8.count < MemoryLayout.size(ofValue: addr.sun_path) else { exit(0) }
withUnsafeMutableBytes(of: &addr.sun_path) { $0.copyBytes(from: path.utf8) }
_ = fcntl(fd, F_SETFL, O_NONBLOCK)
let sent = data.withUnsafeBytes { b in
    withUnsafePointer(to: &addr) {
        $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
            sendto(fd, b.baseAddress, b.count, 0, $0, socklen_t(MemoryLayout<sockaddr_un>.size))
        }
    }
}
// ClaudeBar isn't running: start it when a session begins.
if sent < 0, out["e"] as? String == "SessionStart" {
    let app = Bundle.main.bundlePath
    if app.hasSuffix(".app") {
        let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = ["-g", app]
        try? p.run()
    }
}
exit(0)
