import Darwin
import Foundation

/// Finds running agents by looking at the processes that have a terminal, so none depends on its hooks.
enum Agents {
    static func running() -> [(pid: Int32, tty: String, agent: Agent, path: String, start: Date)] {
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_UID, Int32(getuid())], size = 0
        let one = MemoryLayout<kinfo_proc>.stride
        guard sysctl(&mib, 4, nil, &size, nil, 0) == 0 else { return [] }
        var all = [kinfo_proc](repeating: kinfo_proc(), count: size / one + 32)
        size = all.count * one
        guard sysctl(&mib, 4, &all, &size, nil, 0) == 0 else { return [] }
        var out: [(pid: Int32, tty: String, agent: Agent, path: String, start: Date)] = []
        for p in all.prefix(size / one).sorted(by: { $0.kp_proc.p_starttime.tv_sec < $1.kp_proc.p_starttime.tv_sec }) where p.kp_eproc.e_tdev != -1 {
            let pid = p.kp_proc.p_pid
            guard let agent = Agent(rawValue: name(pid)), let dev = devname(p.kp_eproc.e_tdev, S_IFCHR) else { continue }
            let tty = String(cString: dev)
            if !out.contains(where: { $0.tty == tty }) { out.append((pid, tty, agent, folder(pid), Date(timeIntervalSince1970: Double(p.kp_proc.p_starttime.tv_sec)))) }      // not the ones it started itself
        }
        return out
    }

    /// What you last asked this Claude Code, from its own files. Only needed when ClaudeBar starts after it.
    static func asked(_ pid: Int32) -> String? {
        let root = NSHomeDirectory() + "/.claude/"
        guard let d = FileManager.default.contents(atPath: root + "sessions/\(pid).json"), let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let sid = j["sessionId"] as? String, !sid.contains("/"), let cwd = j["cwd"] as? String,
              let f = FileHandle(forReadingAtPath: root + "projects/" + cwd.replacingOccurrences(of: "[^A-Za-z0-9]", with: "-", options: .regularExpression) + "/\(sid).jsonl"),
              let end = try? f.seekToEnd() else { return nil }
        // Usually near the end, but a long task can push it far back.
        for size: UInt64 in [3_000_000, 20_000_000] {
            try? f.seek(toOffset: end > size ? end - size : 0)
            for l in f.readDataToEndOfFile().split(separator: 10).reversed() where l.count < 100_000 {
                if let a = asked(in: l) { return a }
            }
            if end <= size { break }
        }
        return nil
    }

    /// Something you typed, also while it was working.
    static func asked(in line: Data) -> String? {
        guard line.range(of: Data("\"promptSource\"".utf8)) != nil || line.range(of: Data("\"queued_command\"".utf8)) != nil,
              let j = (try? JSONSerialization.jsonObject(with: line)) as? [String: Any] else { return nil }
        if let a = j["attachment"] as? [String: Any], a["type"] as? String == "queued_command" { return (a["prompt"] as? String).flatMap(Session.request) }
        guard j["type"] as? String == "user", let c = (j["message"] as? [String: Any])?["content"] else { return nil }
        return Session.request(c as? String ?? (c as? [[String: Any]])?.compactMap { $0["text"] as? String }.first ?? "")
    }

    /// When a process was started.
    static func opened(_ pid: Int32) -> Date? {
        var info = kinfo_proc(), size = MemoryLayout<kinfo_proc>.stride, mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard pid > 0, sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return Date(timeIntervalSince1970: Double(info.kp_proc.p_starttime.tv_sec))
    }

    /// The name it was started with: Claude Code's own process name is its version number.
    private static func name(_ pid: Int32) -> String {
        var mib: [Int32] = [CTL_KERN, KERN_PROCARGS2, pid], size = 0
        guard sysctl(&mib, 3, nil, &size, nil, 0) == 0, size > 4 else { return "" }
        var b = [UInt8](repeating: 0, count: size)
        guard sysctl(&mib, 3, &b, &size, nil, 0) == 0 else { return "" }
        let parts = b.dropFirst(4).split(separator: 0, maxSplits: 2)
        return parts.count > 1 ? (String(decoding: parts[1], as: UTF8.self) as NSString).lastPathComponent : ""
    }

    private static func folder(_ pid: Int32) -> String {
        var v = proc_vnodepathinfo()
        guard proc_pidinfo(pid, PROC_PIDVNODEPATHINFO, 0, &v, Int32(MemoryLayout<proc_vnodepathinfo>.size)) > 0 else { return "" }
        return withUnsafeBytes(of: &v.pvi_cdir.vip_path) { String(cString: $0.bindMemory(to: CChar.self).baseAddress!) }
    }

    /// The project a folder or file belongs to: the closest folder above it with a .git, or else with a file that projects have.
    static func project(_ path: String) -> String? {
        let home = NSHomeDirectory() + "/", full = (path as NSString).expandingTildeInPath
        guard full.hasPrefix(home), !full.dropFirst(home.count).hasPrefix("."), !full.hasPrefix(home + "Library/") else { return nil }
        for signs in [[".git"], ["package.json", "Package.swift", "pyproject.toml", "Cargo.toml", "go.mod", "CLAUDE.md", "AGENTS.md", "README.md"]] {
            var at = full as NSString
            while at.length > home.count {
                if signs.contains(where: { FileManager.default.fileExists(atPath: at.appendingPathComponent($0)) }) { return at.lastPathComponent }
                at = at.deletingLastPathComponent as NSString
            }
        }
        return nil
    }

    /// "me — ✳ Fix the login — claude — 80×24" is about "Fix the login".
    static func topic(_ title: String) -> String? {
        for part in title.components(separatedBy: " — ") {
            if let c = part.first, c.isASCII, let cut = part.range(of: " | ") { return String(part[..<cut.lowerBound]) }
            guard let c = part.unicodeScalars.first, !c.isASCII, !c.properties.isAlphabetic, let space = part.firstIndex(of: " ") else { continue }
            let t = part[space...].components(separatedBy: " | ")[0].trimmingCharacters(in: .whitespaces)
            return t.isEmpty || ["Claude Code", "Codex"].contains(t) ? nil : t
        }
        return nil
    }
}
