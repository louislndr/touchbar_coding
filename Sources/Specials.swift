import AppKit

/// How often a scene comes up. The rarest ones are little shows of their own.
enum Rarity: String, CaseIterable {
    case common, uncommon, rare, epic, legendary, mythic, secret, ultimate
    /// One in this many scenes.
    var odds: Int { switch self { case .common: return 1; case .uncommon: return 4; case .rare: return 20; case .epic: return 75; case .legendary: return 300; case .mythic: return 1000; case .secret: return 3000; case .ultimate: return 10_000 } }

    static func roll() -> Rarity {
        if demo, let r = ProcessInfo.processInfo.environment["CLAUDEBAR_RARITY"].flatMap(Rarity.init) { return r }
        for r in allCases.dropFirst().reversed() where Int.random(in: 0..<r.odds) == 0 { return r }
        return .common
    }
}

/// Draws the scenery of a special scene, on a grid of 32 × 15 squares with (0, 0) at the bottom left.
/// `t` goes from 0 to 1 over the whole scene.
struct Stage {
    let c: CGContext
    let t: Double

    private func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Int, _ alpha: CGFloat = 1) {
        c.setFillColor(Style.rgb(color).withAlphaComponent(alpha).cgColor)
        c.fill(CGRect(x: x.rounded() * 2, y: y.rounded() * 2, width: w * 2, height: h * 2))
    }
    private func dots(_ list: [(Double, Double)], _ color: Int) { for (x, y) in list { box(x, y, 1, 1, color) } }
    private func loop(_ times: Double, _ offset: Double = 0) -> Double { (t * times + offset).truncatingRemainder(dividingBy: 1) }
    private static let white = 0xFFFFFF, red = 0xFF6B80, yellow = 0xFFC107, blue = 0x6CB6FF, green = 0x4EBA65, gray = 0x999999, brown = 0xA0703C, orange = 0xFF9F45

    func behind(_ name: String) {
        switch name {
        case "matrix":
            for i in 0..<11 {
                let x = Double(i * 3), head = 15 - loop(3, Double(i * 7 % 11) / 11) * 21
                for k in 0..<5 { box(x, head + Double(k), 1, 1, k == 0 ? 0xCFFFD8 : 0x2FA84F, k == 0 ? 1 : CGFloat(5 - k) / 6) }
            }
        case "disco":
            let colors = [Self.red, Self.yellow, Self.green, Self.blue, 0xC882B4], beat = Int(t * 16)
            for i in 0..<16 { box(Double(i * 2), 0, 2, 1, colors[(i + beat) % 5]) }
            box(26, 13, 1, 2, Self.gray); box(25, 10, 3, 3, beat % 2 == 0 ? Self.white : 0xB1B9F9); box(26, 11, 1, 1, colors[beat % 5])
            box(Double(22 - beat % 4), 6, 1, 1, colors[beat % 5]); box(Double(29 + beat % 3), 7, 1, 1, colors[(beat + 2) % 5])
        case "snow", "rain":
            for i in 0..<12 {
                let y = 15 - loop(name == "rain" ? 7 : 2, Double(i * 5 % 12) / 12) * 16
                box(Double(i * 11 % 32), y, 1, name == "rain" ? 2 : 1, name == "rain" ? Self.blue : Self.white)
            }
            if name == "snow" { box(0, 0, 32, 1, 0xDADDE6) }
        case "space":
            for i in 0..<10 { box(31 - loop(2, Double(i * 3 % 10) / 10) * 32, Double(i * 7 % 15), i % 3 == 0 ? 3 : 1, 1, i % 3 == 0 ? Self.white : Self.gray) }
        case "ufo":
            let x = ufo
            if t > 0.25, t < 0.8 { for k in 0..<4 { box(x - 3 - Double(k), 9 - Double(k * 3), Double(8 + k * 2), 3, 0xBFF7C8, 0.3) } }
        default: moreBehind(name)
        }
    }

    private var ufo: Double { t < 0.2 ? -8 + t / 0.2 * 22 : t < 0.85 ? 14 : 14 + (t - 0.85) / 0.15 * 24 }

    func front(_ name: String) {
        let quick = Int(t * 48)
        switch name {
        case "ufo":
            let x = ufo
            box(x - 1, 13, 4, 2, Self.blue); box(x - 4, 11, 10, 2, Self.gray)
            for k in 0..<3 { box(x - 3 + Double(k * 4 - k), 11, 1, 1, (quick + k) % 3 == 0 ? Self.yellow : Self.red) }
        case "duel":
            // Two sabers meeting in the middle.
            let hit = quick % 6 < 2, lean = hit ? 1.0 : 0.0
            box(24, 5, 1, 2, Self.gray); for k in 0..<7 { box(24 + (Double(k) * 0.35 * lean).rounded(), 7 + Double(k), 1, 1, 0x7FD4FF) }
            box(30, 5, 1, 2, Self.gray); for k in 0..<7 { box(30 - (Double(k) * 0.6 * (lean + 0.3)).rounded(), 7 + Double(k), 1, 1, 0xFF4040) }
            if hit { dots([(27, 13), (26, 11), (29, 14), (27, 9)], Self.yellow) }
        case "fire":
            art(["g....", "gg...", ".ggg.", "..ggg"], 3, 1)
            guard loop(3) > 0.35 else { return }
            for k in 0..<8 {
                let h = Double(1 + k / 2), y = 7 - h / 2 + Double((quick + k) % 2)
                box(Double(23 + k), y, 1, h, k < 3 ? Self.white : k < 5 ? Self.yellow : (quick + k) % 2 == 0 ? Self.orange : Self.red)
            }
        case "pac":
            // Eats its way across, and comes back running from a ghost.
            let going = t < 0.5, u = going ? t / 0.5 : (t - 0.5) / 0.5, x = going ? -6 + u * 40 : 34 - u * 44, open = quick % 2 == 0
            if going { for d in stride(from: 2.0, to: 32, by: 4) where d > x + 4 { box(d, 3, 1, 1, Self.white) } }
            box(x + 1, 1, 3, 5, Self.yellow); box(x, 2, 5, 3, Self.yellow)
            if open { c.clear(CGRect(x: (going ? x + 3 : x).rounded() * 2, y: 6, width: 4, height: 2)) }
            if !going {
                let g = x + 8
                box(g, 1, 5, 4, Self.blue); box(g + 1, 5, 3, 1, Self.blue); box(g + 1, 3, 1, 1, Self.white); box(g + 3, 3, 1, 1, Self.white)
            }
        case "surf":
            let bob = quick % 6 < 3 ? 0.0 : 1.0
            box(6, 1 + bob * 0, 18, 1, Self.yellow); box(24, 2, 1, 1, Self.yellow)
            for i in 0..<16 { box(Double(i * 2), (i + quick / 2) % 4 < 2 ? 0 : 1, 2, 1, (i + quick / 2) % 4 == 0 ? Self.white : Self.blue) }
        case "jetpack":
            for x in [9.0, 18.0] { box(x, 2, 2, Double(1 + quick % 2), Self.orange); box(x, 1 - Double(quick % 2), 1, 1, Self.yellow) }
        case "ninja":
            box(8, 10, 14, 1, Self.red); box(5, 10 - Double(quick % 2), 3, 1, Self.red)
            let x = 24 + loop(6) * 9; box(x, 6, 1, 3, Self.gray); box(x - 1, 7, 3, 1, Self.gray)
        case "skate":
            box(6, 1, 18, 1, Self.red); box(8, 0, 2, 1, Self.white); box(20, 0, 2, 1, Self.white)
            for k in 0..<3 { box(loop(4, Double(k) / 3) * -32 + 32, 0, 3, 1, 0x4A4A4A) }
        case "umbrella":
            box(7, 13, 18, 1, Self.red); box(10, 14, 12, 1, Self.red); box(23, 5, 1, 8, Self.gray)
        case "campfire":
            box(25, 0, 6, 1, Self.brown); box(26, 1, 4, 2, Self.orange); box(27, 3, 2, Double(1 + quick % 3), Self.yellow); box(27, 1, 2, 1, Self.white)
            box(27 + Double(quick % 3) - 1, 7 + loop(4) * 6, 1, 1, Self.gray)
        case "fishing":
            for k in 0..<5 { box(23 + Double(k), 8 + Double(k), 1, 1, Self.brown) }
            let caught = t > 0.55 && t < 0.9
            box(28, caught ? 6 : 1, 1, caught ? 6 : 11, Self.gray)
            for i in 0..<4 { box(24 + Double(i * 2), (i + quick / 4) % 2 == 0 ? 0 : 1, 2, 1, Self.blue) }
            if caught { box(27, 3, 3, 2, Self.orange); box(26, quick % 2 == 0 ? 2 : 4, 1, 2, Self.orange); box(29, 4, 1, 1, Self.white) }
        default: moreFront(name)
        }
    }
}

extension Stage {
    /// Draws rows of letters, which are colors (see Sprite.ink), from the bottom left.
    private func art(_ rows: [String], _ x: Double, _ y: Double, mirrored: Bool = false) {
        for (r, row) in rows.enumerated() {
            for (i, ch) in (mirrored ? String(row.reversed()) : row).enumerated() {
                guard let color = Sprite.ink[ch] else { continue }
                c.setFillColor(color.cgColor)
                c.fill(CGRect(x: (x.rounded() + Double(i)) * 2, y: (y.rounded() + Double(rows.count - 1 - r)) * 2, width: 2, height: 2))
            }
        }
    }
    private var beat: Int { Int(t * 48) }
    private func wave(_ times: Double, _ size: Double) -> Double { sin(t * times * 2 * .pi) * size }

    private func moreBehind(_ name: String) {
        switch name {
        case "deep":
            box(0, 0, 32, 15, 0x123E63)
            for i in 0..<8 { box(Double(i * 13 % 32), loop(2, Double(i * 3 % 8) / 8) * 15, 1, 1, 0xBFE3FF) }
            art(beat / 3 % 2 == 0 ? ["o.oo.", "ooowo", "o.oo."] : [".ooo.", "ooowo", ".ooo."], loop(1) * 42 - 7, 10)
            for x in [1.0, 4, 27, 30] { for k in 0..<4 { box(x + Double((beat / 4 + k) % 2), Double(k), 1, 1, Self.green) } }
        case "beach":
            box(0, 0, 32, 1, 0xF2D9A0); box(1, 10, 4, 4, Self.yellow); box(0, 11, 6, 2, Self.yellow)
            box(28, 1, 1, 8, Self.brown); art(beat / 8 % 2 == 0 ? [".gg.gg.", "ggggggg", "g..g..g"] : ["gg.g.gg", "ggggggg", ".g.g.g."], 25, 9)
        case "leaves":
            for i in 0..<9 { let u = loop(1, Double(i * 4 % 9) / 9); box(Double(i * 11 % 32) + (u * 12).truncatingRemainder(dividingBy: 3), 15 - u * 16, Double(i % 2 + 1), 1, [Self.orange, Self.red, Self.yellow][i % 3]) }
            for i in 0..<11 { box(Double(i * 3), 0, 2, 1, [Self.orange, Self.brown, Self.yellow][i % 3]) }
        case "storm":
            let flash = beat % 16 < 2
            if flash { box(0, 0, 32, 15, 0x3A4560) }
            art([".dddddd.", "dddddddd"], 0, 13); art([".dddddd.", "dddddddd"], 24, 13)
            if beat % 16 < 5 { art(["..yy", ".yy.", "yyyy", ".yy.", ".y..", "y..."], beat / 16 % 2 == 0 ? 2 : 26, 6) }
            for i in 0..<8 { box([1, 3, 5, 7, 25, 27, 29, 31][i], 12 - loop(6, Double(i * 3 % 8) / 8) * 12, 1, 1, Self.blue) }
        case "tetris":
            let done = min(4, Int(t * 5))
            for (i, p) in [(["yy", "yy"], 0.0), (["p.", "p.", "pp"], 4.0), (["gg.", ".gg"], 25.0), (["bbbb"], 28.0)].enumerated() where i <= done {
                art(p.0, p.1, i < done ? 0 : max(0, 14 - (t * 5 - Double(i)) * 15))
            }
            if done == 4 { box(0, 0, 8, 1, beat % 2 == 0 ? Self.white : Self.blue); box(24, 0, 8, 1, beat % 2 == 0 ? Self.white : Self.blue) }
        case "fireworks":
            for (i, p) in [(4.0, 9.0, Self.red), (27.0, 10.0, Self.blue), (15.0, 12.0, Self.yellow), (29.0, 5.0, Self.green)].enumerated() {
                let u = loop(3, Double(i) * 0.27)
                if u < 0.35 { box(p.0, p.1 * u / 0.35, 1, 2, Self.white) } else {
                    let r = (u - 0.35) * 8
                    for k in 0..<8 { let a = Double(k) * .pi / 4; box(p.0 + cos(a) * r, p.1 + sin(a) * r, 1, 1, p.2, CGFloat(1.3 - u)) }
                }
            }
        case "night":
            art([".www.", "www..", "ww...", "www..", ".www."], 26, 9)
            for i in 0..<3 { art(beat / 2 % 2 == i % 2 ? ["d...d", ".ddd."] : [".ddd.", "d...d"], loop(1, Double(i) / 3) * 40 - 6, 11 - Double(i * 4) + wave(3, 1)) }
        case "bang":
            let u = min(1, t / 0.35)
            if t < 0.35 { for k in 0..<4 { let r = u * Double(20 - k * 4); box(16 - r, 7 - r / 2, r * 2, r, [Self.red, Self.orange, Self.yellow, Self.white][k], CGFloat(1.1 - u)) } }
            for i in 0..<14 { let a = Double(i) * 2.4, r = (t < 0.35 ? u : 1 + (t - 0.35)) * Double(6 + i % 5 * 3); box(16 + cos(a) * r, 7 + sin(a) * r / 2, 1, 1, [Self.white, Self.yellow, Self.blue, 0xC882B4][i % 4]) }
        case "crash":
            box(0, 0, 32, 15, 0x0A64C8); art(["..w", ".w.", "w..", "w..", "w..", ".w.", "..w"], 4, 4); box(1, 9, 1, 1, Self.white); box(1, 5, 1, 1, Self.white)
            box(25, 2, 6, 1, 0x8FBCEB); box(25, 2, t * 6, 1, Self.white)
        case "hole":
            for i in 0..<14 { let u = loop(2, Double(i) / 14), a = Double(i) * 1.9 + t * 12, r = (1 - u) * 14; box(27 + cos(a) * r, 7 + sin(a) * r * 0.6, 1, 1, [Self.orange, Self.yellow, 0xC882B4][i % 3]) }
            box(25, 5, 5, 5, Self.orange); box(24, 6, 7, 3, Self.orange); box(25, 6, 5, 3, 0x000000); box(26, 5, 3, 5, 0x000000)
        case "cape": box(8, 2, 2, 8, 0xB3202E); box(22, 2, 2, 8, 0xB3202E); box(7, 0, 2, 4, 0xB3202E); box(23, 0, 2, 4, 0xB3202E)
        case "wings":
            let up = beat / 3 % 2 == 0, w = up ? ["r....", "or...", "oor..", "yoorr", ".yoor"] : ["..rrr", ".roor", "rooyy", "oyy..", "y...."]
            art(w, 4, up ? 7 : 3); art(w, 23, up ? 7 : 3, mirrored: true)
            for i in 0..<8 { box(Double(5 + i * 3), loop(3, Double(i * 3 % 8) / 8) * 13, 1, 1, i % 2 == 0 ? Self.orange : Self.yellow) }
        case "city":
            for (x, h) in [(0.0, 6.0), (3.0, 9.0), (25.0, 8.0), (28.0, 5.0)] {
                let fall = t > 0.6 && x > 24 ? min(h - 1, (t - 0.6) * 20) : 0
                box(x, 0, 3, h - fall, 0x5A6070); for k in 0..<Int((h - fall) / 2) { box(x + 1, Double(k * 2 + 1), 1, 1, (k + beat / 6) % 3 == 0 ? Self.gray : Self.yellow) }
            }
            if t > 0.6 { for k in 0..<5 { box(24 + Double(k * 2), Double((beat + k) % 4), 1, 1, Self.gray) } }
        case "portals":
            for (x, color) in [(1.0, Self.blue), (29.0, Self.orange)] { box(x, 1, 2, 10, color); box(x + (x < 9 ? 0 : 1), 2 + Double(beat / 2 % 8), 1, 1, Self.white) }
        case "clones":
            for i in 0..<4 { art([".cccccc.", ".ckcckc.", "cccccccc", beat / 3 % 2 == i % 2 ? ".c.cc.c." : "..c..c.."], i < 2 ? -0.4 : 24, Double(i % 2) * 7 + Double((beat / 3 + i) % 2)) }
        case "rope": if ropeAngle >= .pi { drawRope() }
        default: break
        }
    }

    /// Down in front, under the feet while it's in the air, and up behind.
    private var ropeAngle: Double { loop(4, 0.86) * 2 * .pi }
    private func drawRope() {
        let y = 6.5 + cos(ropeAngle) * 6.5
        box(7, y, 18, 1, Self.yellow)
        for k in 0..<4 { let v = 6 + (y - 6) * Double(k) / 4; box(6, v, 1, 2, Self.yellow); box(25, v, 1, 2, Self.yellow) }
    }
    /// How high "haunt" floats, so a helmet can follow it.
    static let haunt = [0, 0, 1, 1, 2, 2, 3, 3, 3, 3, 2, 2, 1, 1, 0, 0]

    private func moreFront(_ name: String) {
        let two = beat / 3 % 2 == 0
        switch name {
        case "fangs": box(14, 4, 1, 2, Self.white); box(17, 4, 1, 2, Self.white)
        case "balloon": let y = 8 + wave(1, 1); art([".rr.", "rrwr", "rrrr", ".rr."], 26 + wave(1, 1), y); for k in 0..<4 { box(26 - Double(k) * 0.7, y - 1 - Double(k), 1, 1, Self.gray) }
        case "butterfly": art(two ? ["bb.bb", "bbkbb", ".bkb."] : [".b.b.", ".bkb.", "..k.."], 25 + wave(1, 2), 9 + wave(3, 2)); art(["r", "g", "g"], 28, 0); art(["y", "g"], 3, 0)
        case "plane": art(["ww.....", ".wwww..", "..wwwww", "..dd..."], loop(1) * 46 - 9, 10 + wave(2, 1))
        case "chess": art([".ww.", "wwww", ".ww.", ".ww.", "wwww"], t < 0.5 ? 25 : 28, t > 0.45 && t < 0.55 ? 3 : 1); for k in 0..<8 { box(24 + Double(k), 0, 1, 1, k % 2 == 0 ? Self.white : 0x5A5A5A) }
        case "popcorn": art(["rwrwr", "rwrwr", ".rwr."], 25, 3); dots([(26, 7), (28, 7), (27, 8), (24 + loop(4) * 4, 8 + sin(loop(4) * .pi) * 5)], 0xFFF0B8)
        case "rope": if ropeAngle < .pi { drawRope() }
        case "barbell": let i = Int(t * 36 + 0.01) % 12, y = i < 5 ? 10.0 : i == 5 || i == 11 ? 11 : 12
            box(4, y, 24, 1, Self.gray); for x in [2.0, 28] { box(x, y - 1, 2, 3, Self.red) }
        case "loud": for k in 0..<3 where beat / 4 % 4 > k { box(29 + Double(k), 8 - Double(k), 1, Double(1 + k * 2), Self.yellow) }
        case "sea": for i in 0..<16 { box(Double(i * 2), (i + beat / 3) % 4 < 2 ? 0 : 1, 2, 1, (i + beat / 3) % 4 == 0 ? Self.white : Self.blue) }
        case "pan": box(24, 5, 6, 1, 0x707070); box(30, 6, 2, 1, Self.brown); let u = loop(4); art(["wyyw"], 25, 6 + sin(u * .pi) * 7); art([two ? "o.y.o" : ".o.o."], 24, 3)
        case "easel": box(25, 4, 7, 8, Self.white); box(25, 1, 1, 3, Self.brown); box(31, 1, 1, 3, Self.brown); if t > 0.2 { box(26, 5, 5, 2, Self.green) }; if t > 0.4 { box(29, 9, 2, 2, Self.yellow) }; if t > 0.6 { box(27, 7, 2, 2, Self.red) }
        case "drums": art(["yyy...", ".d....", ".drrrr", ".dwwww", ".drrrr"], 25, 1); box(two ? 25 : 28, two ? 8 : 7, 3, 1, Self.brown); art(["rrrr", "wwww"], 3, 1)
        case "guitar": art([".......nn", "......n..", ".rrrrn...", "rrkkr....", "rrrrr...."], 14, two ? 3 : 4); if beat % 8 < 4 { art([".bb", ".b.", "bb."], 27, 11) }
        case "helmet":
            c.saveGState(); c.translateBy(x: 0, y: CGFloat(Stage.haunt[Int(t * 32 + 0.01) % 16]))
            box(9, 11, 14, 1, 0xDADDE6); box(8, 3, 1, 8, 0xDADDE6); box(23, 3, 1, 8, 0xDADDE6); box(9, 3, 14, 1, 0xDADDE6)
            box(9, 4, 14, 7, 0x9FD8FF, 0.25); box(20, 9, 2, 1, Self.white); box(23, 11, 1, 2, two ? Self.red : Self.gray)
            c.restoreGState()
        case "bees": art([".yy.", "ynny", "yyyy", "ynny", ".yy."], 26, 9); for i in 0..<4 { let a = t * 18 + Double(i) * 1.6; art([two ? ".w" : "w.", "yk"], 15 + cos(a) * 13, 8 + sin(a * 1.3) * 5) }
        case "mail": for i in 0..<2 { art(["wwwwwww", "wdwwwdw", "wwdwdww", "wwwdwww", "wwwwwww"], 25, 15 - loop(1, Double(i) / 2) * 20) }
        case "scope": art(["....dd", "..dddb", "dddd..", ".n.n..", "n...n."], 24, 4); let on = beat / 4 % 3 != 0; art(on ? [".y.", "yyy", ".y."] : ["...", ".y.", "..."], 28, 12)
        case "hoop": box(27, 11, 5, 1, Self.red); art(["w.w.w", ".w.w."], 27, 9); box(31, 11, 1, 4, Self.white); let u = min(1, loop(2) * 1.4); art(["oo", "oo"], 4 + u * 24, u < 0.95 ? 5 + sin(u * .pi * 0.85) * 9 : 5)
        case "car": box(5, 2, 21, 3, Self.red); box(8, 5, 2, 1, Self.red); box(24, 3, 2, 1, Self.yellow); for x in [8.0, 20] { art([".dd.", "dkkd", ".dd."], x, 0) }; for k in 0..<3 { box(4 - loop(6, Double(k) / 3) * 6, Double(2 + k * 3), 2, 1, Self.gray) }
        case "bag": let hit = beat % 8 < 3; box(28, 12, 1, 3, Self.gray); box(hit ? 28 : 26, 4, 4, 8, Self.red); box(hit ? 28 : 26, 9, 4, 1, Self.white); box(hit ? 24 : 23, 6, 3, 3, Self.blue); if hit { dots([(26, 10), (27, 4), (25, 11)], Self.yellow) }
        case "clock": art([".wwwww.", "ww...ww", "w.....w", "w.....w", "w.....w", "ww...ww", ".wwwww."], 25, 5); let a = -t * 25; for k in 0..<3 { box(28 + sin(-a) * Double(k), 8 + cos(a) * Double(k), 1, 1, Self.red) }; for i in 0..<4 { let u = loop(3, Double(i) / 4); box(6 - u * 6, Double(3 + i * 3), 2, 1, 0xC882B4) }
        case "snake": let path = { (i: Int) -> (Double, Double) in let p = ((i % 88) + 88) % 88; return p < 31 ? (Double(p), 0) : p < 44 ? (31, Double(p - 31)) : p < 75 ? (Double(31 - (p - 44)), 13) : (0, Double(13 - (p - 75))) }; for k in 0..<12 { let (x, y) = path(Int(t * 88) - k); box(x, y, 1, 1, k == 0 ? Self.white : Self.green) }; if t < 0.5 { box(31, 13, 1, 1, Self.red) }
        case "decks": art(["kkkkkkk", "kdddkrk", "kdwdkyk", "kdddkgk"], 24, 1); for i in 0..<4 { let h = Double((beat * (i + 3) / 2 + i * 5) % 8 + 1); box(Double(i * 2), 0, 1, h, i % 2 == 0 ? Self.blue : 0xC882B4) }
        case "wire":
            let tilt = wave(3, 1.4); box(0, 0, 32, 1, Self.gray)
            box(3, 5 + tilt, 7, 1, Self.brown); box(10, 5, 12, 1, Self.brown); box(22, 5 - tilt, 7, 1, Self.brown)
        case "train": let x = 34 - loop(1) * 78; art(["..kk....kk", "rrrr.rrrrr", "rwwrrrwwrr", "rrrrrrrrrr", ".kk....kk."], x, 0); for k in 0..<3 { art(["bbbbbbbb", "bwwbbwwb", "bbbbbbbb", ".kk..kk."], x + 11 + Double(k * 9), 0) }; for k in 0..<3 { box(x + 3 + Double(k * 3), 6 + Double(k), 2, 1, Self.gray) }
        case "grave": art([".ddd.", "ddddd", "dkkkd", "ddkdd", "ddddd"], 26, 0); box(0, 0, 32, 1, 0x3F5A35); art(["g.g"], 2, 1)
        case "invaders": let x = Double([0, 1, 2, 1][beat / 6 % 4])
            for k in 0..<2 { art(two ? ["g.g", "ggg", "g.g"] : [".g.", "ggg", ".g."], x + Double(k * 2), k == 0 ? 11 : 6); art(two ? ["p.p", "ppp", "p.p"] : [".p.", "ppp", ".p."], x + 27 - Double(k * 2), k == 0 ? 11 : 6) }
            box(16, 11 + loop(8) * 4, 1, 2, Self.white)
        case "beam": let on = (t > 0.25 && t < 0.42) || (t > 0.62 && t < 0.8); if on { for k in 0..<9 { box(Double(8 + k * 2), Double((beat * 5 + k * 7) % 12), 1, 4, k % 2 == 0 ? Self.white : 0x7FE8FF) } }; box(8, 0, 16, 1, on ? Self.white : 0x3F7F8F)
        case "ice": box(7, 0, 18, 13, 0x9FD8FF, 0.35); box(7, 12, 18, 1, Self.white); box(9, 8, 1, 3, Self.white); box(10, 10, 1, 1, Self.white); for x in [8.0, 14, 21] { box(x, 13, 2, 1, 0xBFE8FF) }; if t > 0.6 { for k in 0..<4 { box(15 + Double(k % 2), Double(12 - k * 2), 1, 2, Self.white) } }
        case "tentacles": for (i, x) in [1.0, 5, 25, 29].enumerated() { let h = Int(min(12, t * 30)) - i % 2 * 3; for k in 0..<max(0, h) { box(x + sin(t * 20 + Double(k) * 0.6 + Double(i)) * 1.4, Double(k), k < 4 ? 2 : 1, 1, k % 3 == 0 ? 0xF0A0D0 : 0xA04C9C) } }
        case "stardust": for i in 0..<8 { let u = loop(2, Double(i) / 8); box(8 - u * 9, 3 + Double(i % 4) * 2 + sin(u * 9), 1, 1, [Self.white, 0xF5B5E0, Self.yellow][i % 3]) }
        case "glitch":
            for i in 0..<5 where (beat / 2 * 7 + i * 3) % 5 < 2 {
                let y = Double((beat / 2 * 5 + i * 4) % 14), x = Double((beat / 2 * 11 + i * 9) % 20)
                c.clear(CGRect(x: 0, y: y * 2, width: 64, height: 2)); box(x, y, 10, 1, i % 2 == 0 ? 0x00E5FF : 0xFF2D6F); box(x + 5, y, 4, 1, Self.white)
            }
        case "konami":
            let up = ["..w..", ".www.", "w.w.w", "..w..", "..w.."], left = ["..w...", ".w....", "wwwwww", ".w....", "..w..."], n = Int(t * 10)
            if n < 8 { let a = n < 4 ? up : left; art([2, 3].contains(n) ? a.reversed() : a, 26, 5, mirrored: [5, 7].contains(n)); for k in 0...n { box(Double(k % 4 * 2), Double(12 - k / 4 * 2), 1, 1, Self.green) } }
            else { art([".gggg.", "gwggwg", "gggggg", ".wkkw.", ".wwww."], 25, 5); for k in 0..<4 { box(Double(k % 2 * 28 + (beat + k) % 4), Double(12 + k % 3), 1, 1, Self.yellow) } }
        case "goat":
            // A mountain goat with golden horns trots in, gets a wave, and hops off again.
            let x = t < 0.25 ? 34 - t / 0.25 * 15 : t < 0.78 ? 19 : 19 + (t - 0.78) / 0.22 * 15, moving = t < 0.25 || t > 0.78, hop = t > 0.78 && two ? 2.0 : 0
            art(["..yyy........", ".y..yy.......", "...wwww......", "..wkwww......", ".wwwwww....w.", "..wwwwwwwwwww", "..w.wwwwwwww.", "....wwwwwwww.", moving && two ? ".....ww..ww.." : "....w.w..w.w.", moving && two ? ".....dd..dd.." : "....d.d..d.d."], x, hop)
            for i in 0..<9 { let u = loop(2, Double(i) / 9); if u < 0.7 { box(x + Double(i * 5 % 13), 1 + u * 19, 1, 1, i % 2 == 0 ? Self.yellow : Self.white, CGFloat(1 - u)) } }
            if t > 0.35, t < 0.75 { art(["r.r", "rrr", ".r."], 15, 11 + wave(6, 1)) }
        default: break
        }
    }
}
