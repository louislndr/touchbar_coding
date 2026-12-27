import AppKit
import QuartzCore

/// One agent in the overview. Top line: project, number and state. Bottom line: what it's doing.
struct Card {
    let id: String, agent: Agent, mood: Mood, tool: String
    /// "#2" tells agents in the same project apart, so it stands out more than the name.
    let name: String, number: String
    var state: String, color: NSColor, time: String
    /// How many subagents are helping.
    let helpers: Int
    var about: String
    let busy: Bool
    /// It needs an answer: yellow. The one you're on: white frame.
    let waiting: Bool, front: Bool
    let action: () -> Void
}

/// Updates in place, so a tap is never lost and the mascot keeps moving.
final class CardView: NSView {
    /// The font of the bottom line, a bit smaller so more fits.
    private static let small = NSFont.monospacedSystemFont(ofSize: 10, weight: .regular)
    private let mascot = Mascot(), hit = NSButton(title: "", target: nil, action: nil)
    private let name = NSTextField(labelWithString: ""), number = NSTextField(labelWithString: ""), time = NSTextField(labelWithString: ""), status = NSTextField(labelWithString: "")
    private var action: () -> Void = {}, drawn = "", card: Card?, changed = Date.distantPast

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        layer?.cornerRadius = 6; layer?.masksToBounds = true
        // Three quarters of the size, which keeps its pixels square.
        mascot.simple = true
        mascot.bounds = CGRect(origin: .zero, size: Mascot.size)
        mascot.setAffineTransform(CGAffineTransform(scaleX: 0.75, y: 0.75))
        mascot.magnificationFilter = .nearest; mascot.minificationFilter = .nearest
        mascot.position = CGPoint(x: 27, y: 13.5)
        layer?.addSublayer(mascot)
        for f in [name, number, time, status] { f.lineBreakMode = .byTruncatingTail; f.cell?.usesSingleLineMode = true; addSubview(f) }
        hit.isBordered = false; hit.isTransparent = true; hit.target = self; hit.action = #selector(tapped)
        addSubview(hit)
    }
    required init?(coder: NSCoder) { fatalError() }
    @objc private func tapped() { action() }

    func show(_ new: Card) {
        var c = new
        // Quick steps follow each other too fast to read: each one stays at least two seconds.
        if let old = card, old.busy, c.busy, old.state != c.state || old.about != c.about {
            if Date().timeIntervalSince(changed) < 2 { c.state = old.state; c.about = old.about } else { changed = Date() }
        } else if card?.busy != c.busy { changed = Date() }
        action = c.action; card = c
        mascot.play(c.mood, tool: c.tool, as: c.agent)
        let key = "\(c.name)|\(c.number)|\(c.state)|\(c.color)|\(c.time)|\(c.helpers)|\(c.about)|\(c.waiting)|\(c.front)"
        guard key != drawn else { return }
        drawn = key
        CATransaction.begin(); CATransaction.setDisableActions(true)
        layer?.backgroundColor = Style.rgb(c.waiting ? 0x3A3018 : c.front ? 0x303030 : 0x242424).cgColor
        layer?.borderWidth = c.front || c.waiting ? 1 : 0
        layer?.borderColor = (c.front ? Style.text : Style.yellow).cgColor
        CATransaction.commit()
        name.attributedStringValue = c.number.isEmpty ? Style.string([(c.name, Style.text, Style.bold)]) : Style.string([(c.name, Style.rgb(0xB8B8B8), Style.font)])
        number.attributedStringValue = Style.string([(c.number, Style.text, Style.bold)])
        needsLayout = true
    }
    func refresh() { mascot.refresh() }

    override func layout() {
        super.layout()
        guard let c = card else { return }
        let x: CGFloat = 52, w = bounds.width - x - 7
        func width(_ f: NSTextField) -> CGFloat { f.stringValue.isEmpty ? 0 : ceil(f.attributedStringValue.size().width) + 4 }
        // The state in words, with the time if there's room. Narrow cards all get a dot instead.
        let narrow = bounds.width < 180, n = width(number)
        time.attributedStringValue = Style.string([(narrow ? "●" : c.state, c.color, Style.bold), (c.time.isEmpty ? "" : " " + c.time, Style.dim, Style.font)])
        if narrow || width(name) + n + width(time) + 4 > w { time.attributedStringValue = Style.string([(narrow ? "●" : c.state, c.color, Style.bold)]) }
        let t = width(time), left = min(width(name), max(0, w - n - t))
        name.frame = NSRect(x: x, y: 13.5, width: left, height: 15)
        number.frame = NSRect(x: x + left + 1, y: 13.5, width: n, height: 15)
        time.frame = NSRect(x: bounds.width - t - 5, y: 13.5, width: t, height: 15)
        let plus = c.helpers > 0 && bounds.width >= 150 ? "+\(c.helpers) " : "", one = NSAttributedString(string: "0", attributes: [.font: Self.small]).size().width
        let about = Session.fit(c.about, max(4, Int((w - 1) / one) - plus.count))
        status.attributedStringValue = Style.string([(plus, Style.text, Style.bold), (about, Style.rgb(0xB0B0B0), Self.small)])
        status.frame = NSRect(x: x, y: 1, width: w + 3, height: 16)
        hit.frame = bounds
    }
}
