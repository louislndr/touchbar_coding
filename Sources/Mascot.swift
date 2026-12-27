import AppKit
import QuartzCore

enum Agent: String { case claude, codex }
enum Mood { case idle, thinking, working, asking, alarmed, done, sleeping, failed }

/// Small pixel pictures, drawn in 2 pt pixels. Letters are colors, see `ink`.
enum Sprite {
    static let ink: [Character: NSColor] = [
        "w": .white, "d": Style.dim, "k": Style.rgb(0x4A4A4A), "r": Style.red, "y": Style.yellow, "g": Style.green,
        "b": Style.rgb(0x6CB6FF), "p": Style.rgb(0xB1B9F9), "n": Style.rgb(0xA0703C), "c": Style.claude, "o": Style.rgb(0xFF9F45),
    ]
    static let hats: [String: [String]] = [
        "none": [],
        "party": [".....yy.....", ".....pp.....", "....pppp....", "...pyppyp..."],
        "headphones": ["..dddddddd..", ".dd......dd."],
        "siren on": ["....rrrr....", "...rrwwrr...", "...dddddd..."],
        "siren off": ["....kkkk....", "...kkkkkk...", "...dddddd..."],
        "nightcap": ["......bbb.w.", "....bbbbbb..", "..wwwwwwww.."],
        "cloud": ["...dddddd...", ".dddddddddd.", "..b..b..b..."],
        "cloud 2": ["...dddddd...", ".dddddddddd.", "...b..b..b.."],
        "crown": ["..y..yy..y..", "..yy.yy.yy..", "..yyryyryy.."],
        "goggles": ["............", "..kkkkkkkk..", "..kbbkkbbk.."],
        "ball left": ["..r.........", "............", "......y...b."],
        "ball up": [".....r......", "............", "..b.......y."],
        "ball right": [".........r..", "............", ".y....b....."],
        "pirate": ["....dddd....", "..ddwwwwdd..", ".dddddddddd."],
        "chef": ["..wwwwwwww..", "..wwwwwwww..", "...wwwwww..."],
        "wizard": [".......p....", ".....ppp....", "....pypppp..", ".pppppppppp."],
        "fedora": ["...nnnnnn...", "...dddddd...", ".nnnnnnnnnn."],
        "horns": [".y........y.", ".yy......yy."],
        "horn": ["......y.....", "......yy....", ".....yyy...."],
        "stars": ["..y......y..", "............", "......y....."],
        "stars 2": ["......y.....", "............", "..y......y.."],
        "hard hat": ["....yyyy....", "...yyyyyy...", ".yyyyyyyyyy."],
    ]
    static let props: [String: [String]] = [
        "none": [],
        "coffee": [".d.d..", "wwww..", "wwwww.", "wwww.."],
        "pencil": ["....rr", "...yy.", "..yy..", ".wy..."],
        "magnifier": [".www..", "wb.bw.", ".www..", "...dd."],
        "book": ["bbwbb.", "bwwwb.", "bbwbb."],
        "hammer": [".dddd.", ".dddd.", "...n..", "...n..", "...n.."],
        "wrench": ["d.d...", "ddd...", ".d....", ".d...."],
        "laptop": ["dddddd", "dbbbbd", "dddddd", "wwwwww"],
        "flag": ["nrrrr.", "nrrr..", "nrrrr.", "n.....", "n....."],
        "globe": [".bgb..", "bggbb.", "bbggb.", ".bgb.."],
        "coffee 2": ["d.d...", "wwww..", "wwwww.", "wwww.."],
        "book flip": ["bb.wb.", "bwwwb.", "bbwbb."],
        "laptop 2": ["dddddd", "dgbbbd", "dddddd", "wwwwww"],
        "laptop 3": ["dddddd", "dggbbd", "dddddd", "wwwwww"],
        "globe 2": [".gbb..", "ggbbg.", "bgbbb.", ".bbg.."],
        "blocks 1": ["......", "......", "......", ".bbb..", ".bbb.."],
        "blocks 2": ["......", ".ggg..", ".ggg..", ".bbb..", ".bbb.."],
        "blocks 3": [".ooo..", ".ggg..", ".ggg..", ".bbb..", ".bbb.."],
        "tube": [".d.d..", ".d.d..", ".dgd..", ".ggg.."],
        "tube 2": [".dgd..", ".d.d..", ".ggg..", ".ggg.."],
        "list 1": ["wwwww.", "wdddw.", "wdddw.", "wwwww."],
        "list 2": ["wwwww.", "wgddw.", "wdddw.", "wwwww."],
        "list 3": ["wwwww.", "wgddw.", "wgddw.", "wwwww."],
        "rocket": ["..r...", ".www..", ".wbw..", ".rwr..", "..o..."],
        "rocket 2": ["..r...", ".www..", ".wbw..", ".rwr..", ".oyo.."],
        "brush": ["....b.", "...bb.", "..n...", ".n...."],
        "brush 2": ["....g.", "...gg.", "..n...", ".n...."],
        "light": ["...yy.", "ddyyyy", "ddyyyy", "...yy."],
        "light off": ["......", "dd....", "dd....", "......"],
        "dish": ["d...b.", "dd.b..", ".dd...", "..dd..", ".dd..."],
        "dish 2": ["d..b.b", "dd..b.", ".dd...", "..dd..", ".dd..."],
        "team": ["......", "..cccc", "..cccc", "..c..c"],
        "team 2": ["..cccc", "..cccc", "..c..c", "......"],
        "gear": ["..d...", ".ddd..", "dd.dd.", ".ddd..", "..d..."],
        "gear 2": ["d...d.", ".ddd..", ".d.d..", ".ddd..", "d...d."],
        "bulb off": [".ddd..", ".ddd..", "..d...", "..k..."],
        "bulb on": [".yyy..", ".yyy..", "..y...", "..d..."],
        "wand": ["....y.", "...yyy", "....y.", "..n...", ".n...."],
        "megaphone": ["....r.", "..rrr.", "wwrrr.", "..rrr.", "....r."],
        "hand": ["o.o.o.", "ooooo.", "ooooo.", ".ooo.."],
        "arrow": ["...y..", "...yy.", "yyyyyy", "...yy.", "...y.."],
        "bell": ["..y...", ".yyy..", ".yyy..", "yyyyy.", "..o..."],
        "bell 2": ["..y...", ".yyy..", ".yyy..", "yyyyy.", "...o.."],
        "trophy": ["yyyyy.", "yyyyy.", ".yyy..", "..y...", ".yyy.."],
        "seed": ["......", "......", "......", ".nnn..", ".nnn.."],
        "sprout": ["......", "......", "..g...", ".nnn..", ".nnn.."],
        "bloom": ["..r...", ".ryr..", "..g...", ".nnn..", ".nnn.."],
        "yoyo": ["..w...", ".rrr..", ".rrr..", "......", "......"],
        "yoyo 2": ["..w...", "..w...", "..w...", ".rrr..", ".rrr.."],
        "small box": ["......", "......", ".nyn..", ".nnn.."],
        "tiny box": ["......", "......", "......", "..n..."],
        "bubble": ["......", ".ww...", "w..w..", ".ww..."],
        "bubble 2": [".www..", "w...w.", "w...w.", ".www.."],
        "box": ["nnyynn", "nnyynn", "nnnnnn", "nnnnnn"],
        "sign": ["yyyyyy", "ykkkky", "yyyyyy", "..n...", "..n..."],
    ]
    static let sparks: [String: [String]] = [
        "none": [], "question": ["yyy", ".y.", ".y."], "rain": [".b.", ".b.", "..."], "confetti": ["r.g", ".y.", "b.o"], "note": [".bb", ".b.", "bb."], "sparkle": [".y.", "yyy", ".y."],
        "code": ["g.g", ".g.", "g.g"], "zzz": ["ddd", ".d.", "ddd"], "sweat": [".b.", "bbb", ".b."],
        "dots": ["...", "ddd", "..."],
        "heart": ["r.r", "rrr", ".r."], "alert": [".y.", ".y.", "...", ".y."], "ha": ["w.w", "...", "www", ".w."],
    ]
}

private struct Pose {
    enum Arm { case down, out, up }
    var left = Arm.out, right = Arm.out
    var look = 0            // eyes: -1 left, 0 ahead, 1 right
    var blink = false
    var step = 0            // legs: -1, 0, 1
    var x = 0, y = 0        // offset in points; y is up
    var squash = false      // legs tucked in
    var flip = false        // upside down
}

/// A way of moving: (number of frames, seconds per frame, pose for each frame).
private struct Move {
    let frames: Int, tick: Double
    let pose: (Int) -> Pose
    init(_ frames: Int, _ tick: Double, _ pose: @escaping (Int) -> Pose) { self.frames = frames; self.tick = tick; self.pose = pose }

    static let all: [String: Move] = [
        // Calm
        "breathe": Move(16, 0.2) { Pose(blink: $0 == 13, y: $0 % 8 < 4 ? 0 : 1) },
        "look": Move(18, 0.2) { Pose(look: $0 < 5 ? -1 : $0 < 8 ? 0 : $0 < 13 ? 1 : 0, blink: $0 == 6 || $0 == 15) },
        "sway": Move(8, 0.25) { i in let s = [0, 1, 2, 1, 0, -1, -2, -1][i]; return Pose(look: s.signum(), x: s) },
        "nod": Move(12, 0.18) { Pose(look: 1, blink: $0 == 11, y: $0 % 6 < 3 ? 0 : 1) },
        "stretch": Move(14, 0.2) { $0 < 4 ? Pose() : $0 < 9 ? Pose(left: .up, right: .up, blink: true, y: 1) : $0 < 10 ? Pose(squash: true) : Pose() },
        "sip": Move(20, 0.2) { Pose(right: $0 > 7 && $0 < 12 ? .up : .out, look: $0 > 5 && $0 < 13 ? 1 : 0, blink: $0 > 8 && $0 < 12) },
        // Thinking
        "ponder": Move(14, 0.2) { Pose(right: .up, look: $0 < 7 ? -1 : 1, blink: $0 == 6 || $0 == 13, y: $0 % 7 > 3 ? 1 : 0) },
        "pace": Move(16, 0.18) { i in Pose(look: i < 8 ? 1 : -1, step: i % 2 == 0 ? -1 : 1, x: (i < 8 ? i : 16 - i) - 4) },
        "scratch": Move(12, 0.12) { Pose(left: $0 < 8 && $0 % 2 == 0 ? .up : .out, look: -1, blink: $0 == 10) },
        "gaze": Move(12, 0.25) { Pose(look: $0 % 6 < 3 ? 1 : 0, blink: $0 == 11, y: $0 % 6 < 3 ? 1 : 0) },
        // Working
        "walk": Move(16, 0.15) { i in Pose(left: i % 2 == 0 ? .out : .down, right: i % 2 == 0 ? .down : .out, look: i < 8 ? 1 : -1, step: i % 2 == 0 ? -1 : 1, x: (i < 8 ? i : 16 - i) - 4, y: i % 2) },
        "jog": Move(8, 0.09) { Pose(left: $0 % 2 == 0 ? .up : .down, right: $0 % 2 == 0 ? .down : .up, look: 1, step: $0 % 2 == 0 ? -1 : 1, y: $0 % 2 * 2) },
        "juggle": Move(12, 0.13) { Pose(left: $0 % 4 < 2 ? .up : .out, right: $0 % 4 < 2 ? .out : .up, look: $0 % 6 < 3 ? -1 : 1) },
        "push": Move(12, 0.13) { Pose(left: .down, right: .out, look: 1, step: $0 % 2 == 0 ? -1 : 1, x: [0, 1, 2, 3, 3, 3, 2, 1, 0, -1, -1, 0][$0]) },
        "press": Move(10, 0.16) { $0 % 5 < 2 ? Pose(right: .up, look: 1, y: 2) : Pose(right: .down, look: 1, squash: true) },
        "tiptoe look": Move(16, 0.16) { i in Pose(right: .out, look: 1, step: i % 4 < 2 ? 0 : 1, x: (i < 8 ? i : 16 - i) / 2 - 2, y: i % 4 < 2 ? 1 : 0) },
        "type": Move(12, 0.09) { Pose(left: $0 % 2 == 0 ? .out : .down, right: $0 % 2 == 0 ? .down : .out, look: 1, blink: $0 == 11) },
        "pound": Move(8, 0.12) { $0 % 4 < 2 ? Pose(right: .up, look: 1, y: 1) : Pose(right: .down, look: 1, squash: $0 % 4 == 2) },
        "scan": Move(16, 0.14) { i in let x = (i < 8 ? i : 16 - i) - 4; return Pose(look: 1, step: i % 4 < 2 ? 0 : 1, x: x) },
        "scribble": Move(10, 0.1) { Pose(right: $0 % 2 == 0 ? .out : .down, look: 1, blink: $0 == 9, x: $0 % 3 - 1) },
        "read": Move(18, 0.22) { Pose(look: $0 % 9 < 7 ? 1 : 0, blink: $0 == 17, y: $0 % 9 == 8 ? 1 : 0) },
        "inspect": Move(14, 0.2) { Pose(right: $0 % 7 < 4 ? .out : .up, look: 1, blink: $0 == 13, x: $0 % 7 < 4 ? 0 : 1) },
        "march": Move(8, 0.16) { Pose(left: $0 % 2 == 0 ? .up : .down, right: $0 % 2 == 0 ? .down : .up, step: $0 % 2 == 0 ? -1 : 1, y: $0 % 2) },
        // Asking
        "wave": Move(14, 0.17) { Pose(right: $0 < 8 && $0 % 2 == 0 ? .up : .out, blink: $0 == 12) },
        "hop": Move(12, 0.11) { i in i < 8 ? Pose(left: .up, right: .up, y: [0, 3, 4, 3][i % 4], squash: i % 4 == 0) : Pose(right: .up) },
        "tiptoe": Move(10, 0.18) { Pose(left: .up, right: $0 % 2 == 0 ? .up : .out, look: 1, y: 1 + $0 % 2) },
        // Alarm
        "shake": Move(12, 0.09) { Pose(left: .up, right: .up, x: $0 < 6 ? ($0 % 2 == 0 ? -1 : 1) : 0) },
        "halt": Move(10, 0.18) { Pose(left: .up, right: .up, look: $0 < 5 ? -1 : 1, blink: $0 == 9) },
        // Party
        "jump": Move(8, 0.1) { i in Pose(left: .up, right: .up, y: [0, 3, 5, 3][i % 4], squash: i % 4 == 0) },
        "backflip": Move(16, 0.09) { i in
            i < 3 ? Pose(left: .down, right: .down, squash: true) : i < 5 ? Pose(left: .up, right: .up, y: 4) : i < 8 ? Pose(left: .up, right: .up, y: 5, flip: true)
                : i < 9 ? Pose(left: .out, right: .out, y: 3) : i < 10 ? Pose(squash: true) : Pose(left: .up, right: .up, blink: i == 13)
        },
        "vanish": Move(48, 0.11) { i in i < 14 ? Pose(look: i < 7 ? -1 : 1) : i < 18 ? Pose(left: .up, right: .up) : i < 32 ? Pose(y: 40) : i < 36 ? Pose(left: .up, right: .up) : Pose(blink: i % 6 == 0) },
        "commute": Move(48, 0.1) { i in      // out on the right, back in from the left
            Pose(look: 1, step: i % 2 == 0 ? -1 : 1, x: i < 24 ? i * 2 : i < 28 ? 90 : (i - 48) * 2 + 2)
        },
        // When you touch it
        "giggle": Move(18, 0.11) { Pose(left: $0 % 4 < 2 ? .up : .out, right: $0 % 4 < 2 ? .out : .up, blink: $0 % 6 > 1, x: $0 % 2 == 0 ? -1 : 1, y: $0 % 2) },
        "cuddle": Move(20, 0.12) { Pose(left: .up, right: .up, blink: $0 > 3 && $0 < 16, x: [0, 1, 2, 1, 0, -1, -2, -1][$0 % 8]) },
        "high five": Move(18, 0.12) { $0 < 5 ? Pose(right: .out, look: 1) : $0 < 13 ? Pose(right: .up, look: 1, x: $0 == 7 || $0 == 8 ? 2 : 0, y: $0 == 7 || $0 == 8 ? 3 : 1) : Pose(blink: $0 == 14) },
        "startle": Move(18, 0.11) { $0 < 6 ? Pose(left: .up, right: .up, y: [2, 5, 6, 5, 2, 0][$0], squash: $0 == 5) : Pose(look: $0 < 11 ? -1 : 1, blink: $0 == 16) },
        "duck": Move(24, 0.11) { i in Pose(left: .up, right: .up, blink: i > 20, y: i < 6 ? -i * 5 : i < 12 ? -26 : i < 15 ? -14 : i < 18 ? -26 : i < 21 ? [-14, 0, 4][i - 18] : 0) },
        "bashful": Move(20, 0.13) { Pose(left: .down, right: .down, look: -1, blink: $0 % 8 > 5, step: $0 % 4 < 2 ? 0 : -1, x: -2) },
        "wobble": Move(24, 0.12) { i in Pose(left: .out, right: .out, look: [-1, 0, 1, 0][i % 4], step: i % 2 == 0 ? -1 : 1, x: [0, 2, 3, 2, 0, -2, -3, -2][i % 8]) },
        "point": Move(16, 0.14) { Pose(left: .down, right: .out, look: 1, x: $0 % 4 < 2 ? 0 : 3) },
        "haunt": Move(16, 0.16) { Pose(look: $0 < 8 ? 1 : -1, y: Stage.haunt[$0]) },
        "stare": Move(16, 0.2) { Pose(left: .down, right: .down, blink: $0 == 15) },
        "skip": Move(12, 0.1) { Pose(left: .out, right: .out, y: [0, 0, 0, 0, 0, 1, 3, 4, 4, 3, 1, 0][$0], squash: $0 == 4 || $0 == 11) },
        "lift": Move(12, 0.15) { Pose(left: .up, right: .up, blink: $0 == 5 || $0 == 6, squash: $0 < 5) },
        "welcome": Move(48, 0.12) { i in
            Pose(right: i > 15 && i < 36 && i % 4 < 2 ? .up : .out, look: 1, blink: i == 30, step: i < 10 || i > 37 ? i % 2 : 0, x: i < 10 ? -i : i < 38 ? -10 : i - 48)
        },
        "swim": Move(16, 0.16) { i in Pose(left: i % 4 < 2 ? .up : .down, right: i % 4 < 2 ? .up : .down, look: 1, step: i % 2 == 0 ? -1 : 1, y: [2, 3, 4, 5, 5, 4, 3, 2, 1, 1, 0, 0, 0, 1, 1, 2][i], squash: i % 4 < 2) },
        "hover": Move(16, 0.15) { Pose(left: .down, right: .down, look: 1, y: [3, 4, 5, 5, 5, 4, 3, 3, 4, 5, 5, 5, 4, 3, 3, 3][$0], squash: true) },
        "shuffle": Move(12, 0.12) { Pose(left: .out, right: .out, look: 1, step: $0 % 2 == 0 ? -1 : 1, x: [0, 1, 2, 2, 1, 0, -1, -2, -2, -1, 0, 0][$0]) },
        "abducted": Move(48, 0.12) { i in
            i < 10 ? Pose(look: -1) : i < 14 ? Pose(left: .up, right: .up) : i < 27 ? Pose(left: .up, right: .up, step: i % 2 == 0 ? -1 : 1, y: i - 13)
                : i < 38 ? Pose(left: .up, right: .up, blink: true, y: 40) : i < 41 ? Pose(left: .up, right: .up, y: 41 - i) : Pose(blink: i % 3 == 0, squash: i < 43)
        },
        "float": Move(16, 0.16) { Pose(left: .out, right: .out, blink: true, y: [0, 1, 2, 3, 4, 5, 5, 5, 5, 5, 4, 3, 2, 1, 0, 0][$0], squash: $0 > 1 && $0 < 14) },
        "handstand": Move(16, 0.14) { i in i < 2 ? Pose(squash: true) : i < 14 ? Pose(left: .up, right: .up, look: i % 4 < 2 ? -1 : 1, step: i % 2 == 0 ? -1 : 1, x: i % 4 < 2 ? -1 : 1, y: 2, flip: true) : Pose(blink: i == 14) },
        "tap foot": Move(12, 0.16) { Pose(left: .down, right: .down, look: $0 < 6 ? -1 : 1, step: $0 % 2, y: 0) },
        "peek": Move(16, 0.16) { i in Pose(left: .down, right: .down, look: i < 8 ? -1 : 1, blink: i == 7 || i == 15, x: i < 7 ? -3 : i < 8 ? 0 : i < 15 ? 3 : 0, squash: i % 8 == 7) },
        "spin": Move(12, 0.1) { i in Pose(left: i % 6 < 3 ? .up : .out, right: i % 6 < 3 ? .out : .up, look: [-1, 0, 1, 1, 0, -1][i % 6], blink: i % 6 == 4, y: i % 3 == 1 ? 2 : 0) },
        "proud": Move(14, 0.18) { Pose(left: .out, right: $0 < 10 ? .up : .out, blink: $0 == 7 || $0 == 12, y: $0 % 4 < 2 ? 1 : 0) },
        "dance": Move(8, 0.17) { i in Pose(left: i % 4 < 2 ? .up : .down, right: i % 4 < 2 ? .down : .up, look: i % 4 < 2 ? -1 : 1, step: i % 2 == 0 ? -1 : 1, x: i % 4 < 2 ? -2 : 2, y: i % 2) },
        // Down
        "sleep": Move(8, 0.45) { Pose(left: .down, right: .down, blink: true, y: $0 % 8 < 4 ? 0 : 1, squash: true) },
        "sulk": Move(12, 0.3) { Pose(left: .down, right: .down, look: $0 < 6 ? -1 : 0, blink: $0 == 10, squash: true) },
        "tremble": Move(12, 0.08) { Pose(left: .down, right: .down, x: $0 < 6 ? ($0 % 2 == 0 ? -1 : 1) : 0, squash: true) },
    ]
}

/// One small scene: a movement with the thing it's done with. They're put together by hand, so what
/// the mascot does always matches what the agent does.
private struct Act: Hashable {
    var move = "breathe", hat = "none", prop = "none", spark = "none"
    /// Only for special scenes: a name, the color it turns, and the scenery.
    var name = "", tint = "", stage = "", home = "", rarity = Rarity.common
    init(_ move: String = "breathe", _ prop: String = "none", hat: String = "none", spark: String = "none") {
        self.move = move; self.prop = prop; self.hat = hat; self.spark = spark
        if ["handstand", "juggle", "float"].contains(move) || prop.hasPrefix("rocket") || hat == "goggles" || prop.hasPrefix("dish") || prop.hasPrefix("seed") { rarity = .uncommon }
    }
    init(_ rarity: Rarity, _ name: String, _ move: String, _ prop: String = "none", hat: String = "none", spark: String = "none", tint: String = "", stage: String = "") {
        self.init(move, prop, hat: hat, spark: spark)
        self.rarity = rarity; self.name = name; self.tint = tint; self.stage = stage
    }
    var special: Bool { !name.isEmpty }

    /// The rarer scenes, each in the one situation it fits (see `home`).
    static let specials: [Act] = [
        S(.uncommon, "Balloon", "gaze", stage: "balloon", in: "idle"), S(.uncommon, "Butterfly", "look", stage: "butterfly", in: "think"),
        S(.uncommon, "Paper plane", "tiptoe", stage: "plane", in: "agents"), S(.uncommon, "Chess", "ponder", stage: "chess", in: "think"),
        S(.uncommon, "Popcorn", "read", stage: "popcorn", in: "bash"), S(.uncommon, "Jump rope", "skip", stage: "rope", in: "bash"),
        S(.uncommon, "Weightlifter", "lift", stage: "barbell", in: "build"), S(.uncommon, "Megaphone", "wave", "megaphone", stage: "loud", in: "ask"),
        S(.rare, "Skater", "sway", stage: "skate", in: "bash"), S(.rare, "Rainy day", "breathe", stage: "umbrella+rain", in: "fail"),
        S(.rare, "Campfire", "look", stage: "campfire", in: "idle"), S(.rare, "Gone fishing", "gaze", stage: "fishing", in: "search"),
        S(.rare, "Snow day", "sleep", hat: "nightcap", stage: "snow", in: "sleep"), S(.rare, "Ghost", "haunt", tint: "ghost", in: "sleep"),
        S(.rare, "Pirate", "sway", hat: "pirate", stage: "sea", in: "search"), S(.rare, "Chef", "inspect", hat: "chef", stage: "pan", in: "build"),
        S(.rare, "Wizard", "wave", "wand", hat: "wizard", spark: "sparkle", in: "edit"), S(.rare, "Detective", "scan", "magnifier", hat: "fedora", in: "search"),
        S(.rare, "Painter", "scribble", stage: "easel", in: "edit"), S(.rare, "Drummer", "type", stage: "drums", in: "bash"),
        S(.rare, "Rock star", "dance", stage: "guitar", in: "done"), S(.rare, "Astronaut", "haunt", stage: "helmet+space", in: "web"),
        S(.rare, "Beach day", "sip", stage: "beach", in: "idle"), S(.rare, "Bee attack", "shake", stage: "bees", in: "test"),
        S(.rare, "Mail", "wave", stage: "mail", in: "ask"), S(.rare, "Telescope", "gaze", stage: "scope", in: "web"),
        S(.rare, "Autumn", "look", stage: "leaves", in: "read"), S(.rare, "Slam dunk", "jump", stage: "hoop", in: "done"), S(.rare, "Race car", "sway", stage: "car", in: "git"),
        S(.epic, "The Matrix", "type", "laptop|laptop 2|laptop 3|laptop", tint: "green", stage: "matrix", in: "bash"), S(.epic, "Surf's up", "tiptoe", stage: "surf", in: "web"),
        S(.epic, "Jetpack", "hover", stage: "jetpack+space", in: "git"), S(.epic, "Disco", "dance", stage: "disco", in: "done"), S(.epic, "Ninja", "type", tint: "dark", stage: "ninja", in: "edit"),
        S(.epic, "Boxing", "shuffle", stage: "bag", in: "test"), S(.epic, "Deep sea", "swim", stage: "deep", in: "read"), S(.epic, "Thunderstorm", "halt", stage: "storm", in: "alarm"),
        S(.epic, "Time machine", "spin", stage: "clock", in: "compact"), S(.epic, "Tetris", "march", stage: "tetris", in: "compact"),
        S(.epic, "Snake", "look", stage: "snake", in: "other"), S(.epic, "DJ", "nod", hat: "headphones", stage: "decks", in: "edit"), S(.epic, "Fireworks", "jump", stage: "fireworks", in: "done"),
        S(.epic, "Tightrope", "walk", stage: "wire", in: "git"), S(.epic, "Train", "hop", stage: "train", in: "agents"), S(.epic, "Vampire", "stare", tint: "#7A6F9B", stage: "night+cape+fangs", in: "sleep"),
        S(.epic, "Zombie", "sway", tint: "#7FA05A", stage: "grave", in: "fail"), S(.epic, "Space invaders", "look", stage: "invaders", in: "test"),
        S(.legendary, "Abducted", "abducted", stage: "ufo", in: "idle"), S(.legendary, "Solid gold", "proud", "trophy", hat: "crown", spark: "sparkle", tint: "gold", in: "done"),
        S(.legendary, "Rainbow", "dance", hat: "party", spark: "confetti", tint: "rainbow", in: "done"), S(.legendary, "Saber duel", "shuffle", stage: "duel", in: "test"),
        S(.legendary, "Dragon", "breathe", hat: "horns", tint: "green", stage: "fire", in: "alarm"), S(.legendary, "Pac-Man", "hop", stage: "pac", in: "search"),
        S(.legendary, "Teleport", "vanish", stage: "beam", in: "web"), S(.legendary, "Black hole", "tremble", stage: "hole", in: "compact"),
        S(.legendary, "Frozen", "breathe", tint: "#8FC7EA", stage: "ice", in: "think"), S(.legendary, "Clone army", "march", stage: "clones", in: "agents"),
        S(.legendary, "Portals", "commute", stage: "portals", in: "git"), S(.legendary, "City stomp", "hop", stage: "city", in: "build"),
        S(.mythic, "Phoenix", "hover", tint: "#FF7A3D", stage: "wings", in: "fail"), S(.mythic, "Kraken", "tremble", stage: "sea+tentacles", in: "search"),
        S(.mythic, "Unicorn", "jog", hat: "horn", tint: "#F4F0FA", stage: "stardust", in: "other"), S(.mythic, "Glitch", "shake", stage: "glitch", in: "test"),
        S(.mythic, "Big bang", "vanish", stage: "bang", in: "think"),
        S(.secret, "Blue screen", "sulk", stage: "crash", in: "fail"), S(.secret, "Cheat code", "spin", hat: "none|none|none|none|none|none|none|none|none|crown|crown", stage: "konami", in: "bash"),
        S(.ultimate, "Pyjamas the GOAT", "welcome", stage: "goat", in: "idle"),
    ]
    private static func S(_ r: Rarity, _ name: String, _ move: String, _ prop: String = "none", hat: String = "none", spark: String = "none", tint: String = "", stage: String = "", in home: String) -> Act {
        var a = Act(r, name, move, prop, hat: hat, spark: spark, tint: tint, stage: stage)
        a.home = home
        return a
    }

    /// What it does when you touch it. The last three are for when it's poked a lot, asleep, or needs an answer.
    static let touches: [Act] = [
        S(.common, "Hearts", "cuddle", spark: "heart", in: "touch"), S(.common, "Ticklish", "giggle", spark: "ha", in: "touch"), S(.common, "High five", "high five", "hand", in: "touch"),
        S(.common, "Startled", "startle", spark: "alert", in: "touch"), S(.common, "Peekaboo", "duck", in: "touch"), S(.common, "Blushing", "bashful", spark: "heart", tint: "#F0829A", in: "touch"),
        S(.common, "Dizzy", "wobble", hat: "stars|stars 2", in: "touch"), S(.common, "Woken up", "startle", hat: "nightcap", spark: "alert", in: "touch"),
        S(.common, "Answer me", "point", "arrow", in: "touch"),
    ]

    /// The situation, in the words `specials` uses.
    static func home(_ m: Mood, tool: String) -> String {
        switch m {
        case .idle: return "idle"
        case .thinking: return tool == "compact" ? "compact" : "think"
        case .asking: return "ask"
        case .alarmed: return "alarm"
        case .done: return "done"
        case .sleeping: return "sleep"
        case .failed: return "fail"
        case .working:
            switch tool {
            case "test", "build", "git": return tool
            case "Bash", "PowerShell": return "bash"
            case "Edit", "MultiEdit", "NotebookEdit", "Write", "apply_patch": return "edit"
            case "Read": return "read"
            case "Grep", "Glob": return "search"
            case "WebFetch", "WebSearch": return "web"
            case "Agent", "Task": return "agents"
            default: return "other"
            }
        }
    }

    /// Everything that can come up in a situation, from common to secret.
    static func all(_ m: Mood, tool: String) -> [Act] {
        let here = home(m, tool: tool)
        return (scenes(m, tool: tool) + specials.filter { $0.home == here }).enumerated()
            .sorted { ($0.element.rarity.odds, $0.offset) < ($1.element.rarity.odds, $1.offset) }.map(\.element)
    }

    /// "a|b|c" plays those pictures one after another.
    static func scenes(_ m: Mood, tool: String) -> [Act] {
        let code = "laptop|laptop 2|laptop 3|laptop", list = "list 1|list 2|list 3|list 3", blocks = "blocks 1|blocks 2|blocks 3|blocks 3"
        let search = [Act("scan", "magnifier"), Act("inspect", "magnifier"), Act("tiptoe look", "light"), Act("scan", "light|light|light off|light")]
        switch m {
        case .idle: return [Act("breathe"), Act("look"), Act("stretch"), Act("sip", "coffee|coffee 2"), Act("sway", hat: "headphones", spark: "note"),
                            Act("nod", "yoyo|yoyo 2"), Act("gaze", "seed|sprout|bloom|bloom|bloom"), Act("juggle", hat: "ball left|ball up|ball right|ball up"), Act("breathe", "bubble|bubble 2")]
        case .thinking where tool == "compact": return [Act("press", "box|small box|tiny box"), Act("press", "box|box|small box|tiny box", hat: "hard hat")]
        case .thinking: return [Act("ponder", spark: "dots"), Act("scratch", spark: "dots"), Act("pace"), Act("gaze", spark: "dots"), Act("ponder", "bulb off|bulb off|bulb off|bulb on|bulb on"), Act("ponder", "list 1|list 1|list 2|list 2"),
                                Act("float", spark: "dots"), Act("handstand"), Act("tap foot", spark: "dots"), Act("peek"), Act("spin", spark: "dots")]
        case .working:
            switch tool {
            case "test": return [Act("inspect", "tube|tube 2", hat: "goggles"), Act("nod", list), Act("scribble", list)]
            case "build": return [Act("pound", "hammer", hat: "hard hat"), Act("pound", "wrench", hat: "hard hat"), Act("march", blocks, hat: "hard hat"), Act("nod", "gear|gear 2", hat: "hard hat")]
            case "git": return [Act("walk", "box"), Act("jog", "box"), Act("push", "box"), Act("jump", "rocket|rocket 2")]
            case "Bash", "PowerShell": return [Act("type", code), Act("tiptoe", "rocket|rocket 2"),
                                              Act("jog", spark: "sweat"), Act("push", "gear|gear 2"), Act("handstand", spark: "code"), Act("type", code, hat: "goggles")]
            case "Edit", "MultiEdit", "NotebookEdit", "Write", "apply_patch":
                return [Act("scribble", "pencil"), Act("type", code, spark: "code"), Act("scribble", "brush|brush 2"), Act("type", code, hat: "headphones", spark: "note")]
            case "Read": return [Act("read", "book|book|book|book flip"), Act("read", "book|book|book|book flip", hat: "headphones"), Act("sip", "book")]
            case "Grep", "Glob": return search
            case "WebFetch", "WebSearch": return [Act("inspect", "globe|globe 2"), Act("walk", "globe|globe 2"), Act("gaze", "dish|dish 2")]
            case "Agent", "Task": return [Act("march", "flag"), Act("march", "team|team 2"), Act("wave", "team|team 2"), Act("walk", "team|team 2")]
            default: return [Act("pound", "wrench"), Act("nod", "gear|gear 2")]
            }
        case .asking: return [Act("wave", spark: "question"), Act("hop"), Act("tiptoe", "bell|bell 2"), Act("wave", "flag"), Act("hop", spark: "question")]
        case .alarmed: return [Act("halt", "sign"), Act("shake", "sign"), Act("halt", hat: "siren on|siren off"), Act("shake", "sign", hat: "siren on|siren off")]
        case .done: return [Act("backflip", spark: "sparkle"), Act("backflip", spark: "confetti"), Act("jump", spark: "sparkle"), Act("dance", spark: "note"), Act("dance", hat: "headphones", spark: "note"),
                            Act("jump", hat: "party", spark: "confetti"), Act("spin", hat: "party", spark: "confetti"), Act("proud", "trophy", spark: "sparkle"), Act("proud", "trophy", hat: "crown")]
        case .sleeping: return [Act("sleep", spark: "zzz"), Act("sleep", hat: "nightcap", spark: "zzz"), Act("sleep", "bubble|bubble 2", hat: "nightcap")]
        case .failed: return [Act("sulk"), Act("tremble", spark: "sweat"), Act("sulk", hat: "cloud|cloud 2")]
        }
    }
}

/// Claude Code's pixel mascot, on the same grid as the block characters it's drawn with in the
/// terminal (▐▛███▜▌ / ▝▜█████▛▘ / ▘▘ ▝▝), or a small robot for Codex. Core Animation plays the
/// frames, so the app does nothing between changes.
final class Mascot: CALayer {
    static let size = CGSize(width: 64, height: 30)
    private var agent = Agent.claude, mood: Mood?, tool = ""
    /// While working, small changes wait for the current animation to finish.
    private var pending: (Mood, String)?
    private var next = Date.distantPast, idleSince = Date(), started = Date.distantPast
    private var asked: Mood?      // what play() was last given
    private var current: Act?, lastTouch: Act?, touched: [Date] = [], reacting = false, isDizzy = false
    private var event = false      // a rare one is playing, or was the last one
    private var hold = 15.0      // seconds before it can change with the work
    /// When each scene was last shown, so all of them get their turn before one comes back.
    private var shown: [Act: Date] = [:]

    override init() { super.init(); contentsScale = 2; contentsGravity = .center }
    /// For the overview: always the same animation for the same action, and nothing rare.
    var simple = false
    override init(layer: Any) { super.init(layer: layer) }
    required init?(coder: NSCoder) { fatalError() }

    /// How many different animations there are.
    static var count: Int {
        let tools = ["test", "build", "git", "Bash", "Edit", "Read", "Grep", "WebFetch", "Agent", "other"]
        let moods: [Mood] = [.idle, .thinking, .asking, .alarmed, .done, .sleeping, .failed]
        return Set(tools.flatMap { Act.scenes(.working, tool: $0) } + moods.flatMap { Act.scenes($0, tool: "") } + Act.scenes(.thinking, tool: "compact") + Act.specials + Act.touches).count
    }

    func play(_ m: Mood, tool t: String, as a: Agent) {
        let working = { (m: Mood?) in m == .working || m == .thinking }
        let same = (m == asked && !working(m)) || (m == mood && t == tool) || (working(m) && working(mood) && Date().timeIntervalSince(started) < hold)
        asked = m
        if a != agent { mood = nil } else if same { if working(m) { pending = m == mood && t == tool ? nil : (m, t) }; return }
        mood = m; tool = t; agent = a; pending = nil; idleSince = Date()
        perform()
    }

    /// Called about once a second: moves on to another animation now and then.
    func refresh() {
        // Follow what the agent does, but not faster than you can see.
        guard Date() >= next || (pending != nil && Date().timeIntervalSince(started) >= hold) else { return }
        if let (m, t) = pending { mood = m; tool = t; pending = nil }
        if mood == .done { mood = .idle; idleSince = Date() }       // the party ends after one round
        if mood == .idle, Date().timeIntervalSince(idleSince) > 180 { mood = .sleeping }
        perform()
    }

    private func perform() {
        guard let mood else { return }
        if simple {
            let act = Act.scenes(mood, tool: tool)[0]
            started = Date(); hold = 3; event = false; next = started.addingTimeInterval(mood == .done ? 10 : 30)
            if act != current { current = act; _ = show(act, once: false) }
            return
        }
        let scenes = Act.all(mood, tool: tool)
        func pick(_ from: [Act]) -> Act? {      // whichever was shown the longest ago
            let oldest = from.map { shown[$0] ?? .distantPast }.min()
            return from.filter { (shown[$0] ?? .distantPast) == oldest }.randomElement()
        }
        // If this situation has nothing that rare, the next level down that it does have.
        // Never two rare ones in a row.
        let roll = event ? 1 : Rarity.roll().odds, level = scenes.map(\.rarity.odds).filter { $0 <= roll }.max() ?? 1
        let act = pick(scenes.filter { $0.rarity.odds == level }) ?? scenes[0]
        shown[act] = Date(); started = Date(); hold = 15; event = act.rarity != .common; reacting = false; isDizzy = false
        next = Date().addingTimeInterval(mood == .done ? 10 : .random(in: 25...35))
        current = act
        let a = show(act, once: event)
        guard event else { return }
        // Anything rarer than common is an event: it plays once, then a common one takes over.
        hold = a; next = started.addingTimeInterval(a)
        let mine = started
        DispatchQueue.main.asyncAfter(deadline: .now() + a) { [weak self] in
            guard let self, self.started == mine else { return }
            self.next = .distantPast; self.refresh()
        }
    }

    /// Reacts to a tap, then goes back to what it was doing.
    func touch() {
        guard let mood, let before = current else { return }
        // A small bounce right away, whatever else is going on.
        let bounce = CAKeyframeAnimation(keyPath: "transform.scale")
        bounce.values = [1, 0.86, 1.08, 1]; bounce.duration = 0.25
        add(bounce, forKey: "touch")
        touched = touched.filter { Date().timeIntervalSince($0) < 3 } + [Date()]
        let dizzy = touched.count >= 5
        // An event isn't cut short, and one reaction finishes before the next.
        guard !(event && Date() < next), !reacting || (dizzy && !isDizzy) else { return }
        let all = Act.touches, name = dizzy ? "Dizzy" : mood == .sleeping ? "Woken up" : mood == .asking || mood == .alarmed ? "Answer me" : ""
        let act = all.first { $0.name == name } ?? all.prefix(6).filter { $0 != lastTouch }.randomElement()!
        lastTouch = act; reacting = true; isDizzy = dizzy
        started = Date()
        let time = show(act, once: true), mine = started
        hold = time + 0.1; next = max(next, started.addingTimeInterval(time + 5))
        DispatchQueue.main.asyncAfter(deadline: .now() + time) { [weak self] in
            guard let self, self.started == mine else { return }      // something more important came up
            self.reacting = false; self.isDizzy = false
            _ = self.show(before, once: false)
        }
    }

    /// Plays a scene, and gives how long one round takes.
    private func show(_ act: Act, once: Bool) -> Double {
        let (images, tick) = frames(act)
        CATransaction.begin(); CATransaction.setDisableActions(true)
        contents = images.first
        CATransaction.commit()
        let a = CAKeyframeAnimation(keyPath: "contents")
        a.values = images; a.calculationMode = .discrete
        a.duration = Double(images.count) * tick; a.repeatCount = once ? 1 : .infinity
        add(a, forKey: "act")
        return a.duration
    }

    private func frames(_ act: Act) -> ([CGImage], Double) {
        let move = Move.all[act.move]!
        let color = mood == .failed ? Style.red : mood == .sleeping ? Style.dim : Style.accent(agent)
        // Sparks drift over their own cycle, so play the movement at least twice per loop.
        let pictures = [act.hat, act.prop].map { $0.components(separatedBy: "|").count }.max()!
        let n = move.frames * max(1, Int((max(act.home == "touch" ? 2.0 : act.special ? 4.8 : act.rarity != .common && !["handstand", "float"].contains(act.move) ? 4.0 : 2.0, Double(pictures) * 0.45) / (Double(move.frames) * move.tick)).rounded()))
        let images = (0..<n).compactMap { draw(move.pose($0 % move.frames), act, Double($0) / Double(n), Double($0) * move.tick, color) }
        return (images, move.tick)
    }

    // MARK: - Pixels

    private func draw(_ p: Pose, _ act: Act, _ t: Double, _ clock: Double, _ normal: NSColor) -> CGImage? {
        guard let c = CGContext(data: nil, width: Int(Self.size.width) * 2, height: Int(Self.size.height) * 2, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.scaleBy(x: 2, y: 2); c.setShouldAntialias(false)
        let stage = Stage(c: c, t: t), scenery = act.stage.components(separatedBy: "+")
        scenery.forEach(stage.behind)
        let color: NSColor
        switch act.tint {
        case "gold": color = Style.rgb(Int(clock / 0.15) % 12 == 0 ? 0xFFF3B0 : 0xF5B921)
        case "green": color = Style.rgb(0x4EBA65)
        case "ghost": color = Style.rgb(0xDADDE6).withAlphaComponent(0.6)
        case "dark": color = Style.rgb(0x55555F)
        case "rainbow": color = Style.rainbow[Int(clock / 0.2) % Style.rainbow.count]
        case let hex where hex.hasPrefix("#"): color = Style.rgb(Int(hex.dropFirst(), radix: 16) ?? 0xFFFFFF)
        default: color = normal
        }
        func now(_ names: String) -> String { let all = names.components(separatedBy: "|"); return all[Int(clock / 0.45) % all.count] }
        let hatRows = Sprite.hats[now(act.hat)] ?? []
        let lift = act.special ? p.y : min(p.y, hatRows.count > 2 ? 2 : 5)      // keep tall hats on the bar
        let ox = 14 + CGFloat(p.x), oy = 1 + CGFloat(lift) - (p.squash ? 2 : 0)
        func fill(_ row: Int, _ cols: ClosedRange<Int>, _ height: CGFloat = 4) {
            c.fill(CGRect(x: ox + CGFloat(cols.lowerBound) * 2, y: oy + CGFloat(4 - row) * 4 + 4 - height, width: CGFloat(cols.count) * 2, height: height))
        }
        if p.flip { c.saveGState(); c.translateBy(x: 0, y: 2 * oy + 20); c.scaleBy(x: 1, y: -1) }
        c.setFillColor(color.cgColor)
        fill(0, agent == .codex ? 4...13 : 3...14)
        for r in 1...3 { fill(r, 3...14) }
        for (arm, cols) in [(p.left, 1...2), (p.right, 15...16)] {
            switch arm {
            case .out: fill(2, cols)
            case .down: fill(3, cols)
            case .up: fill(0, cols); fill(1, cols)
            }
        }
        for leg in [4, 6, 11, 13] { fill(4, (leg + p.step)...(leg + p.step), p.squash ? 2 : 4) }
        let look = CGFloat(p.look) * 2
        func hole(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat = 2, _ h: CGFloat = 2) { c.clear(CGRect(x: ox + x + look, y: oy + y, width: w, height: h)) }
        if agent == .codex {        // a face like a prompt: >_
            hole(10, 15); hole(12, 13); hole(10, 11)
            if !p.blink { hole(17, 11, 6) }
        } else if !p.blink { hole(10, 12, 2, 4); hole(24, 12, 2, 4) }

        if p.flip { c.restoreGState() }
        sprite(hatRows, x: ox + 6, bottom: oy + 20, c)
        let hand: CGFloat = p.right == .up ? 12 : p.right == .out ? 8 : 4
        sprite(Sprite.props[now(act.prop)] ?? [], x: ox + 34, bottom: oy + hand, c, top: 30)
        if let s = Sprite.sparks[act.spark], !s.isEmpty {
            for (k, x) in [CGFloat(1), 6].enumerated() {
                let u = (t + Double(k) * 0.5).truncatingRemainder(dividingBy: 1)
                c.setAlpha(u > 0.75 ? CGFloat(1 - u) * 4 : 1)
                sprite(s, x: x, bottom: 8 + (CGFloat(u) * 8).rounded() * 2, c)
            }
            c.setAlpha(1)
        }
        for f in scenery.reversed() { stage.front(f) }
        return c.makeImage()
    }

    private func sprite(_ rows: [String], x: CGFloat, bottom: CGFloat, _ c: CGContext, top: CGFloat? = nil) {
        let h = CGFloat(rows.count) * 2
        let y0 = top.map { min(bottom, $0 - h) } ?? bottom
        for (r, row) in rows.enumerated() {
            for (i, ch) in row.enumerated() {
                guard let color = Sprite.ink[ch] else { continue }
                c.setFillColor(color.cgColor)
                c.fill(CGRect(x: x + CGFloat(i) * 2, y: y0 + h - CGFloat(r + 1) * 2, width: 2, height: 2))
            }
        }
    }

    /// Every scene as an animated picture, plus a list of them, for the web page (see gallery.sh).
    static func export(to folder: String) {
        let groups: [(String, String, Mood, String)] = [
            ("Thinking", "While it's working out what to do", .thinking, ""), ("Running a command", "Any other command", .working, "Bash"),
            ("Testing", "Commands that test or lint", .working, "test"), ("Building", "Commands that build or install", .working, "build"),
            ("Git", "Commits, pushes and other git commands", .working, "git"), ("Editing", "Writing or changing files", .working, "Edit"),
            ("Reading", "Opening a file", .working, "Read"), ("Searching", "Looking through files", .working, "Grep"),
            ("On the web", "Searching or opening pages", .working, "WebSearch"), ("Subagents", "Handing work to other agents", .working, "Agent"),
            ("Other tools", "Anything else, like connectors", .working, "other"), ("Compacting", "Shrinking the conversation", .thinking, "compact"),
            ("Needs you", "A question or permission", .asking, ""), ("Careful", "A command that can delete or overwrite", .alarmed, ""),
            ("Done", "For about ten seconds", .done, ""), ("Waiting", "Between your messages", .idle, ""),
            ("Asleep", "After three quiet minutes, or when interrupted", .sleeping, ""), ("Went wrong", "The turn failed", .failed, "")]
        var list: [[String: Any]] = []
        func add(_ title: String, _ when: String, _ mood: Mood, _ acts: [Act]) {
            let g = list.count
            var scenes: [[String: String]] = []
            for (n, act) in acts.enumerated() {
                for agent in [Agent.claude, .codex] {
                    let m = Mascot(); m.agent = agent; m.mood = mood
                    let (images, tick) = m.frames(act), url = URL(fileURLWithPath: "\(folder)/\(agent.rawValue)-\(g)-\(n).png")
                    guard let d = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, images.count, nil) else { continue }
                    CGImageDestinationSetProperties(d, [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGLoopCount: 0]] as CFDictionary)
                    for i in images { CGImageDestinationAddImage(d, i, [kCGImagePropertyPNGDictionary: [kCGImagePropertyAPNGDelayTime: tick]] as CFDictionary) }
                    CGImageDestinationFinalize(d)
                }
                let plain = { (s: String) in s.components(separatedBy: "|")[0].replacingOccurrences(of: #" (\d|up|left|on|off)$"#, with: "", options: .regularExpression) }
                let name = act.special ? act.name : ([act.move] + [act.prop, act.hat, act.spark].filter { $0 != "none" }.map(plain)).joined(separator: " + ")
                scenes.append(["name": name, "rarity": act.rarity.rawValue])
            }
            list.append(["title": title, "when": when, "scenes": scenes])
        }
        for (title, when, mood, tool) in groups { add(title, when, mood, Act.all(mood, tool: tool)) }
        add("When you touch it", "Tap the mascot on the Touch Bar", .idle, Act.touches)
        try? JSONSerialization.data(withJSONObject: list).write(to: URL(fileURLWithPath: folder + "/scenes.json"))
    }

    /// Every scene at three moments, to check the drawings.
    static func gallery() -> CGImage? {
        let m = Mascot()
        let tools = ["test", "build", "git", "Bash", "Edit", "Read", "Grep", "WebFetch", "Agent"].map { Act.scenes(.working, tool: $0) }
        let groups = tools + [Act.scenes(.thinking, tool: "compact")] + [Mood.idle, .thinking, .asking, .alarmed, .done, .sleeping, .failed].map { Act.scenes($0, tool: "") }
        let w = 128, h = 62, cols = 9 * 2
        guard let c = CGContext(data: nil, width: cols * w, height: groups.count * h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        c.setFillColor(Style.background.cgColor); c.fill(CGRect(x: 0, y: 0, width: cols * w, height: groups.count * h))
        for (row, g) in groups.enumerated() {
            for (i, a) in g.enumerated() {
                for k in 0..<2 {
                    let move = Move.all[a.move]!, f = k == 0 ? 2 : 6
                    if let img = m.draw(move.pose(f % move.frames), a, 0.3, k == 0 ? 0 : 1.0, Style.claude) {
                        c.draw(img, in: CGRect(x: (i * 2 + k) * w, y: (groups.count - 1 - row) * h + 1, width: 128, height: 60))
                    }
                }
            }
        }
        return c.makeImage()
    }
}
