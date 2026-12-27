/// Goes to the next permission mode in order of how much it allows. Claude Code's ⇧⇥ has its own order,
/// so this says, after each press, whether to press again.
struct ModeWalk {
    static let order = ["plan", "default", "acceptEdits", "auto", "bypassPermissions"]
    private let start: String
    private var targets: [String]
    private var presses = 0
    /// Modes this session doesn't offer, found by going all the way around.
    private(set) var missing: Set<String>

    init(from mode: String, missing: Set<String> = []) {
        start = mode; self.missing = missing
        let i = Self.order.firstIndex(of: mode) ?? -1
        targets = (1..<Self.order.count + (i < 0 ? 1 : 0)).map { Self.order[(i + $0) % Self.order.count] }.filter { !missing.contains($0) }
    }

    /// Whether to press ⇧⇥ (again), now that this mode is on screen.
    mutating func shouldPress(at mode: String) -> Bool {
        if presses > 0, mode == start, let t = targets.first { missing.insert(t); targets.removeFirst() }
        guard let target = targets.first, mode != target, presses < 12 else { return false }
        presses += 1
        return true
    }
}
