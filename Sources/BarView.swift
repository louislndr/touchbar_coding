import AppKit
import QuartzCore

/// Terminal's font and Claude Code's dark theme colors. Each color means one thing:
/// blue is working, yellow needs you, green is done, red is dangerous or failed, and orange is only ever Claude. Everything else is
/// white or gray, and the main choice is filled in.
enum Style {
    static let size: CGFloat = 11
    static let font = NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    static let bold = NSFont.monospacedSystemFont(ofSize: size, weight: .bold)
    static func rgb(_ h: Int) -> NSColor {
        NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: 1)
    }
    static let background = rgb(0x171717), text = NSColor.white, dim = rgb(0x999999), line = rgb(0x5A5A5A)
    static let claude = rgb(0xD77757), green = rgb(0x4EBA65), red = rgb(0xFF453A), yellow = rgb(0xFFC107)

    static let codex = rgb(0xDADDE6)        // like its robot, everywhere
    static func accent(_ a: Agent) -> NSColor { a == .codex ? codex : claude }
    static let blue = rgb(0x6CB6FF), orange = rgb(0xFF9F45)
    static let rainbow = [0xEB5F57, 0xF58B57, 0xFAC35F, 0x91C882, 0x82AADC, 0x9B82C8, 0xC882B4].map(rgb)

    static func string(_ parts: [(String, NSColor, NSFont)], centered: Bool = false) -> NSAttributedString {
        let p = NSMutableParagraphStyle(); p.lineBreakMode = .byTruncatingTail
        p.alignment = centered ? .center : .natural
        let s = NSMutableAttributedString()
        for (t, c, f) in parts { s.append(NSAttributedString(string: t, attributes: [.foregroundColor: c, .font: f, .paragraphStyle: p])) }
        return s
    }
}

/// Fixed places, measured from the right edge, so nothing moves when the content changes.
enum Place {
    static let gap: CGFloat = 6
    static let corner = (right: CGFloat(1), width: CGFloat(140))
    static let first = (right: CGFloat(147), width: CGFloat(64)), second = (right: CGFloat(217), width: CGFloat(64))
    static let grid: CGFloat = 34
    static func tab(_ i: Int) -> (right: CGFloat, width: CGFloat) { (287 + CGFloat(i) * 98, 92) }
}

struct BarButton {
    let title: String
    var at: (right: CGFloat, width: CGFloat)
    var color = Style.text
    /// The main choice: solid, like selected text.
    var filled = false
    /// An agent's tab: no box, a colored mark, and a line under the current one.
    var tab: (mark: String, color: NSColor, current: Bool)?
    /// Two quiet lines instead of a box, like the text on the left.
    var lines: [(text: String, color: NSColor)] = []
    /// The second line in moving rainbow letters, like /buddy.
    var rainbow = false
    let action: () -> Void

    /// Changes when the button has to be drawn again.
    var look: String { "\(title)|\(lines)|\(at)|\(color)|\(filled)|\(tab.map { "\($0)" } ?? "")" }
    var label: NSAttributedString {
        let room = Int((at.width - 12) / 6.8) - (tab == nil ? 0 : 2)
        let text = title.count > room ? title.prefix(max(1, room - 1)).trimmingCharacters(in: .whitespaces) + "…" : title
        let font = filled || color == Style.red ? Style.bold : Style.font
        return Style.string([(tab.map { $0.mark + " " } ?? "", tab?.color ?? color, Style.bold), (text, filled ? Style.background : color, font)], centered: true)
    }
}

/// [esc] [grid] (mascot)  ✻ Incubating… (2m 40s · ↓ 8.5k tokens)       [no] [yes]  5h 62% · 7d 81% left
///                   ⎿  Run the tests                                           ⏵⏵ auto mode on
final class BarView: NSView {
    var barWidth: CGFloat = 1085 { didSet { invalidateIntrinsicContentSize(); needsLayout = true } }
    var onEsc: (() -> Void)?, onGrid: (() -> Void)?

    private let title = NSTextField(labelWithString: ""), detail = NSTextField(labelWithString: "")
    private let elbow = NSTextField(labelWithString: "⎿")
    private let mark = CALayer(), mascot = Mascot()
    private var esc: NSButton!, grid: NSButton!
    private var tiles: [CALayer] = [], gridColors: [NSColor] = [], gridOn = false
    private let poke = NSButton(title: "", target: nil, action: nil)
    /// By place, so a button that stays the same is kept, even while a finger is on it.
    private var buttons: [Int: (view: NSButton, spec: BarButton)] = [:]
    private var agent = Agent.claude, shimmering = false
    private var detailColor = Style.dim

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.backgroundColor = Style.background.cgColor
        layer?.cornerRadius = 5
        mark.contentsGravity = .center; mark.contentsScale = 2
        layer?.addSublayer(mark); layer?.addSublayer(mascot)
        esc = key(BarButton(title: "esc", at: (0, 60)) {}, #selector(escTapped))
        grid = key(BarButton(title: "", at: (0, Place.grid)) {}, #selector(gridTapped)); grid.isHidden = true
        elbow.attributedStringValue = Style.string([("⎿", Style.dim, Style.font)])
        // Invisible, over the mascot.
        poke.target = self; poke.action = #selector(poked); poke.isBordered = false; poke.isTransparent = true
        addSubview(poke)
        if demo, ProcessInfo.processInfo.environment["CLAUDEBAR_TOUCH"] != nil {
            for t in [4.0, 9, 9.3, 9.6, 9.9, 10.2] { DispatchQueue.main.asyncAfter(deadline: .now() + t) { [weak self] in self?.poke.performClick(nil) } }
        }
        for f in [title, detail, elbow] { f.lineBreakMode = .byTruncatingTail; f.cell?.usesSingleLineMode = true; addSubview(f) }
    }
    required init?(coder: NSCoder) { fatalError() }
    override var intrinsicContentSize: NSSize { NSSize(width: barWidth, height: 30) }

    // MARK: - Content

    /// `title`: the part before "(" is bold, like Claude Code's tool lines.
    func show(agent: Agent, mood: Mood, tool: String, mark m: String, color: NSColor, title t: String, detail d: String, name: String = "", bright: Bool, working: Bool, buttons b: [BarButton]) {
        if !cards.isEmpty { cards.values.forEach { $0.removeFromSuperview() }; cards = [:]; order = []; single(true) }
        self.agent = agent; shimmering = agent == .codex && working
        elbow.attributedStringValue = Style.string([(agent == .codex ? "└" : "⎿", Style.dim, Style.font)])
        title.stringValue = ""
        setTitle(t, name)
        detailColor = bright ? Style.text : Style.dim
        detail.stringValue = ""
        setDetail(d)
        setMark(m, color, spinning: working)
        mascot.play(mood, tool: tool, as: agent)
        place(b)
    }

    // MARK: - Overview

    /// The button next to esc: one tile per agent, in the color of its state. Lit while the overview is on.
    func setGrid(_ colors: [NSColor], on: Bool) {
        guard colors != gridColors || on != gridOn else { return }
        if colors.isEmpty != gridColors.isEmpty { needsLayout = true }
        gridColors = colors; gridOn = on
        grid.isHidden = colors.isEmpty
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        grid.layer?.borderColor = (colors.contains(Style.yellow) ? Style.yellow : on ? Style.text : Style.line).cgColor
        tiles.forEach { $0.removeFromSuperlayer() }
        let n = min(6, colors.count), columns = n > 4 ? 3 : 2, rows = (n + columns - 1) / columns, w: CGFloat = 7, h: CGFloat = 6, gap: CGFloat = 2
        let x0 = (Place.grid - CGFloat(columns) * (w + gap) + gap) / 2, y0 = (28 - CGFloat(rows) * (h + gap) + gap) / 2
        tiles = colors.prefix(6).enumerated().map { i, color in
            let t = CALayer(), row = i / columns
            t.backgroundColor = color.cgColor; t.cornerRadius = 1
            t.frame = CGRect(x: x0 + CGFloat(i % columns) * (w + gap), y: y0 + CGFloat(grid.isFlipped ? row : rows - 1 - row) * (h + gap), width: w, height: h)
            grid.layer?.addSublayer(t)
            return t
        }
    }
    /// Where everything after the buttons on the left starts.
    private var left: CGFloat { esc.frame.maxX + (gridColors.isEmpty ? 0 : Place.gap + Place.grid) }

    private var cards: [String: CardView] = [:], order: [String] = []

    /// Every agent next to each other instead of one.
    func show(cards new: [Card], corner: BarButton) {
        if cards.isEmpty { single(false) }
        for (id, v) in cards where !new.contains(where: { $0.id == id }) { v.removeFromSuperview(); cards[id] = nil }
        for c in new {
            let v = cards[c.id] ?? CardView()
            if cards[c.id] == nil { cards[c.id] = v; addSubview(v) }
            v.show(c)
        }
        order = new.map(\.id)
        place([corner])
    }

    private func single(_ on: Bool) {
        for v in [title, detail, elbow, poke] { v.isHidden = !on }
        CATransaction.begin(); CATransaction.setDisableActions(true)
        mark.isHidden = !on; mascot.isHidden = !on
        CATransaction.commit()
    }

    private func place(_ b: [BarButton]) {
        let wanted = Dictionary(b.map { (Int($0.at.right), $0) }, uniquingKeysWith: { a, _ in a })
        for (place, old) in buttons where wanted[place]?.look != old.spec.look { old.view.removeFromSuperview(); buttons[place] = nil }
        for (place, spec) in wanted {
            let view = buttons[place]?.view ?? key(spec, #selector(tapped(_:)))
            view.tag = place
            buttons[place] = (view, spec)
        }
        needsLayout = true
    }

    func refreshMascot() { if cards.isEmpty { mascot.refresh() } else { cards.values.forEach { $0.refresh() } } }

    /// The part in brackets is dimmed, like Claude Code's own status line.
    func setTitle(_ t: String, _ name: String = "") {
        let end = name.isEmpty ? "" : "  " + name
        guard title.stringValue != t + end else { return }
        let cut = t.range(of: " (")?.lowerBound ?? t.endIndex
        title.attributedStringValue = Style.string([(String(t[..<cut]), Style.text, Style.bold), (String(t[cut...]), Style.dim, Style.font), (end, Style.dim, Style.bold)])
        shimmer(shimmering ? CGFloat(t[..<cut].count) * 6.8 + 2 : nil)
    }

    /// Codex's working line: a light that sweeps over the first words every two seconds.
    private func shimmer(_ width: CGFloat?) {
        title.wantsLayer = true
        guard let width else { title.layer?.mask = nil; return }
        if title.layer?.mask?.sublayers?.first?.frame.width == width { return }
        let mask = CALayer(), words = CAGradientLayer(), rest = CALayer()
        mask.frame = CGRect(x: 0, y: 0, width: 1100, height: 20)
        words.frame = CGRect(x: 0, y: 0, width: width, height: 20)
        words.startPoint = CGPoint(x: 0, y: 0.5); words.endPoint = CGPoint(x: 1, y: 0.5)
        let low = NSColor.black.withAlphaComponent(0.45).cgColor
        words.colors = [low, low, NSColor.black.cgColor, low, low]
        let band = 34 / width
        let sweep = CABasicAnimation(keyPath: "locations")
        sweep.fromValue = [-1 - 3 * band, -2 * band, -band, 0, 1].map { NSNumber(value: Double($0)) }
        sweep.toValue = [0, 1, 1 + band, 1 + 2 * band, 2 + 3 * band].map { NSNumber(value: Double($0)) }
        sweep.duration = 2; sweep.repeatCount = .infinity
        words.add(sweep, forKey: "sweep")
        rest.frame = CGRect(x: width, y: 0, width: 1100, height: 20); rest.backgroundColor = NSColor.black.cgColor
        mask.sublayers = [words, rest]
        title.layer?.mask = mask
    }

    /// Whether a second line fits next to these buttons.
    func fits(_ s: String, _ b: [BarButton]) -> Bool {
        let used = b.map { $0.at.right + $0.at.width }.max() ?? 0
        return NSAttributedString(string: s, attributes: [.font: Style.font]).size().width <= barWidth - used - 172 - (gridColors.isEmpty ? 0 : Place.gap + Place.grid)
    }

    func setDetail(_ s: String) {
        if detail.stringValue != s { detail.attributedStringValue = Style.string([(s, detailColor, Style.font)]) }
    }

    private func key(_ spec: BarButton, _ action: Selector) -> NSButton {
        let b = NSButton(title: "", target: self, action: action)
        b.isBordered = false
        b.wantsLayer = true
        b.layer?.cornerRadius = 5
        if !spec.lines.isEmpty {
            let text = CALayer()
            text.frame = CGRect(x: 0, y: 0, width: spec.at.width, height: 28); text.contentsScale = 2
            text.contents = Self.twoLines(spec, 0)
            if spec.rainbow {
                let a = CAKeyframeAnimation(keyPath: "contents")
                a.values = Style.rainbow.indices.compactMap { Self.twoLines(spec, $0) }
                a.calculationMode = .discrete; a.duration = 0.98; a.repeatCount = .infinity; a.isRemovedOnCompletion = false
                text.add(a, forKey: "rainbow")
            }
            b.layer?.addSublayer(text)
        } else if let t = spec.tab {
            if t.current {
                let line = CALayer(); line.backgroundColor = Style.text.cgColor
                line.frame = CGRect(x: 10, y: b.isFlipped ? 26 : 1, width: spec.at.width - 20, height: 1)
                b.layer?.addSublayer(line)
            }
        } else {
            b.layer?.borderWidth = 1
            b.layer?.borderColor = (spec.color == Style.red ? spec.color : Style.line).cgColor
            if spec.filled { b.layer?.backgroundColor = spec.color.cgColor }
        }
        b.attributedTitle = spec.label
        b.cell?.lineBreakMode = .byTruncatingTail
        b.frame.size = NSSize(width: spec.at.width, height: 28)
        addSubview(b)
        return b
    }

    private static func twoLines(_ spec: BarButton, _ shift: Int) -> CGImage? {
        let w = Int(spec.at.width)
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w * 2, pixelsHigh: 56, bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = NSSize(width: w, height: 28)
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        for (i, l) in spec.lines.enumerated() {
            let t = NSMutableAttributedString(string: l.text, attributes: [.font: Style.font, .foregroundColor: l.color])
            if i == 1, spec.rainbow {
                for n in 0..<t.length {
                    t.addAttribute(.foregroundColor, value: Style.rainbow[(n + Style.rainbow.count - shift) % Style.rainbow.count], range: NSRange(location: n, length: 1))
                }
            }
            t.draw(at: NSPoint(x: CGFloat(w) - ceil(t.size().width) - 3, y: i == 0 ? 14 : 1))
        }
        return rep.cgImage
    }

    @objc private func tapped(_ b: NSButton) { buttons[b.tag]?.spec.action() }
    @objc private func poked() { mascot.touch() }
    @objc private func gridTapped() { onGrid?() }
    @objc private func escTapped() { onEsc?() }

    // MARK: - Layout

    override func layout() {
        super.layout()
        CATransaction.begin(); CATransaction.setDisableActions(true)
        esc.frame.origin = NSPoint(x: 1, y: 1)
        grid.frame.origin = NSPoint(x: esc.frame.maxX + Place.gap, y: 1)
        var right = barWidth - 6
        for (view, spec) in buttons.values {
            view.frame.origin = NSPoint(x: barWidth - spec.at.right - spec.at.width, y: 1)
            right = min(right, view.frame.minX - 10)
        }
        let start = left + Place.gap, room = barWidth - Place.corner.right - Place.corner.width - Place.gap - start
        let each = (room - Place.gap * CGFloat(max(0, order.count - 1))) / CGFloat(max(1, order.count))
        for (i, id) in order.enumerated() {
            guard let v = cards[id] else { continue }
            let old = v.frame.minX, new = !v.frame.isEmpty
            v.frame = NSRect(x: (start + CGFloat(i) * (each + Place.gap)).rounded(), y: 1, width: each.rounded(.down), height: 28)
            guard new, abs(old - v.frame.minX) > 1 else { continue }
            // Slides to its new place, so you can see where it went. A tap already counts there.
            let a = CABasicAnimation(keyPath: "position.x")
            a.fromValue = old - v.frame.minX; a.toValue = 0; a.isAdditive = true
            a.duration = 0.35; a.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            v.layer?.add(a, forKey: "slide")
        }
        mascot.frame = CGRect(origin: CGPoint(x: left + 4, y: 0), size: Mascot.size)
        poke.frame = mascot.frame
        let x = mascot.frame.maxX + 4
        mark.frame = CGRect(x: x, y: 13.5, width: 14, height: 14)
        elbow.frame = NSRect(x: x + 14, y: 1.5, width: 14, height: 15)
        title.frame = NSRect(x: x + 16, y: 14.5, width: max(0, right - x - 16), height: 15)
        detail.frame = NSRect(x: x + 32, y: 1.5, width: max(0, right - x - 32), height: 15)
        CATransaction.commit()
    }

    // MARK: - Status mark

    /// Claude Code's spinner, run by Core Animation so the app itself stays idle.
    private var spinner: Agent?
    private static let frames = ["·", "✢", "✳", "✶", "✻", "✽", "✽", "✻", "✶", "✳", "✢"]

    private func setMark(_ s: String, _ color: NSColor, spinning: Bool) {
        CATransaction.begin(); CATransaction.setDisableActions(true)
        mark.contents = Self.image(s, color)
        CATransaction.commit()
        guard spinning else { return mark.removeAnimation(forKey: "spin") }
        guard mark.animation(forKey: "spin") == nil || spinner != agent else { return }
        spinner = agent
        let a = CAKeyframeAnimation(keyPath: "contents")
        // Codex blinks a dot instead.
        let frames = agent == .codex ? ["•", "◦"] : Self.frames
        a.values = frames.enumerated().compactMap { Self.image($1, agent == .codex && $0 == 1 ? Style.dim : color) }
        a.calculationMode = .discrete
        a.duration = agent == .codex ? 1.2 : 0.12 * Double(frames.count); a.repeatCount = .infinity
        mark.add(a, forKey: "spin")
    }

    private static func image(_ s: String, _ color: NSColor) -> CGImage? {
        guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 28, pixelsHigh: 28, bitsPerSample: 8, samplesPerPixel: 4,
                                         hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { return nil }
        rep.size = NSSize(width: 14, height: 14)
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let t = NSAttributedString(string: s, attributes: [.font: Style.font, .foregroundColor: color])
        let z = t.size()
        t.draw(at: NSPoint(x: (14 - z.width) / 2, y: (14 - z.height) / 2))
        return rep.cgImage
    }
}
