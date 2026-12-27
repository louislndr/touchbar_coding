import Foundation
enum Agent: String { case claude, codex }     // the app's own is with the drawing code
var failed = 0
func check<T: Equatable>(_ name: String, _ got: T, _ want: T) { if got != want { failed += 1; print("FAIL \(name)\n  got  \(got)\n  want \(want)") } }
let rule = String(repeating: "─", count: 60)
let foot = "  ⏵⏵ auto mode on · 1 shell · esc to interrupt · ↓ to manage"
var s = Screen(tty: "t", text: "text\n✽ Incubating… (2m 40s · ↓ 8.5k tokens)\n     \n\(rule)\n❯ Press up to edit queued messages          \n\(rule)\n\(foot)     Pyjamas\n")
check("verb", s.verb, "Incubating…"); check("info", s.info, "2m 40s · ↓ 8.5k tokens"); check("mode", s.mode, "auto")
check("input", s.input, "Press up to edit queued messages"); check("no menu", s.menu, nil)
s = Screen(tty: "t", text: "✻ Tinkering… (12s · ↑ 900 tokens · thinking with high effort)\n\(rule)\n❯\u{a0}\n\(rule)\n  ⏸ manual mode on")
check("info without extras", s.info, "12s · ↑ 900 tokens"); check("empty input", s.input, ""); check("manual", s.mode, "default")
s = Screen(tty: "t", text: "✻ Cooked for 2m 3s\n\(rule)\n❯ yes\n\(rule)\n  ⏵⏵ accept edits on (shift+tab to cycle)")
check("finished", s.verb, nil); check("typed", s.input, "yes"); check("edits", s.mode, "acceptEdits")
s = Screen(tty: "t", text: " Bash command\n   npm install zod\n Do you want to proceed?\n ❯ 1. Yes\n   2. Yes, and don't ask again for npm install commands\n   3. No\n\n Esc to cancel · Tab to amend\n")
check("numbered", s.menu, Menu(options: ["Yes", "Yes, and don't ask again for npm install commands", "No"], focused: 0, question: "Do you want to proceed?"))
s = Screen(tty: "t", text: " Do you want to proceed?\n   Yes\n ❯ No\n\n Esc to cancel\n")
check("plain, second selected", s.menu, Menu(options: ["Yes", "No"], focused: 1, question: "Do you want to proceed?"))
s = Screen(tty: "t", text: " Trust this folder?\n /private/tmp/x\n Learn more: https://x.y\n ❯ No, exit\n   Yes, I trust this folder\n enter to confirm · esc to cancel\n")
check("trust", s.menu, Menu(options: ["No, exit", "Yes, I trust this folder"], focused: 0, question: "Trust this folder?"))
s = Screen(tty: "t", text: "│ Which database?\n│   1. Postgres\n│      Solid default\n│ ❯ 2. SQLite\n│      One file\n│   3. Type something\n Enter to select · Esc to cancel")
check("descriptions", s.menu, Menu(options: ["Postgres", "SQLite", "Type something"], focused: 1, question: "Which database?"))
s = Screen(tty: "t", text: "  Would you like to run the following command?\n  $ npm test\n› 1. Yes, proceed (y)\n  2. No, and tell Codex what to do differently (esc)\n  Press enter to confirm or esc to cancel")
check("codex", s.menu, Menu(options: ["Yes, proceed (y)", "No, and tell Codex what to do differently (esc)"], focused: 0, question: "Would you like to run the following command?", subject: "$ npm test"))
// From a real screenshot: a prompt while there's text in the box.
let ask = " A quote after an opening brace in this command can't be checked before it runs\n\n Do you want to proceed?\n"
let three = ["Yes", "Yes, and switch to auto mode · auto mode handles these prompts for you", "No"]
s = Screen(tty: "t", text: ask + "   1. Yes\n   2. \(three[1])\n   3. No\n↑ 11 more lines\n  Send or clear your message to answer · ctrl+s to stash\n\n\(rule)\n❯ make it blue\n\(rule)\n\n  ⏸ manual mode on")
check("prompt with a draft", s.menu, Menu(options: three, focused: nil, question: "Do you want to proceed?")); check("the draft", s.input, "make it blue"); check("draft mode", s.mode, "default")
s = Screen(tty: "t", text: ask + " ❯ 1. Yes\n   2. \(three[1])\n   3. No\n\n Esc to cancel · Tab to amend\n\(rule)\n❯ \n\(rule)\n  ⏸ manual mode on")
check("prompt above an empty box", s.menu, Menu(options: three, focused: 0, question: "Do you want to proceed?"))
let dashes = String(repeating: "╌", count: 60)
s = Screen(tty: "t", text: " │ s.save(S+'/sheet.png')\n │ E\n\(dashes)\n\n │ Dangerous rm operation on possibly-empty variable path\n ⚠ Claude Code will automatically block this request in 1:54, to avoid holding up an unattended session\n\n\n Do you want to proceed?\n   1. Yes\n   2. No\n ↑ 2 more lines\n  Send or clear your message to answer · ctrl+s to stash\n\n\(rule)\n❯ make it faster\n\(rule)\n\n  ⏵⏵ auto mode on (shift+tab to cycle)")
check("prompt with a time limit", s.menu, Menu(options: ["Yes", "No"], focused: nil, question: "Do you want to proceed?"))
s = Screen(tty: "t", text: "⏺ Pick one:\n  1. Install it\n  2. Skip it\n\n✻ Cooked for 3s\n\(rule)\n❯ \n\(rule)\n  ⏵⏵ auto mode on (shift+tab to cycle) · esc to interrupt")
check("a list in an answer", s.menu, nil)
s = Screen(tty: "t", text: "Steps:\n❯ 1. Install\n  2. Run\nthat's it, then press go\nme@mac ~ %")
check("text that looks like a menu", s.menu, nil)
check("plain shell", Screen(tty: "t", text: "me@mac ~ % ls\nauto mode on\n").mode, nil)
check("topic", Agents.topic("me — ◐ Fixing the login page — caffeinate ◂ claude — 177×41"), "Fixing the login page")
check("codex topic", Agents.topic("me — ⠏ Respond to greeting | me — codex — 80×24"), "Respond to greeting")
check("no topic", Agents.topic("me — -zsh — 80×24"), nil); check("no topic yet", Agents.topic("me — ✳ Claude Code — claude — 80×24"), nil)
s = Screen(tty: "t", text: "• Working (12s • esc to interrupt)\n› Ask Codex to do anything\n  GPT-6.1 Terra high · ~ · Respond to greeting\n  ← for agents · ? for shortcuts")
check("codex box", s.codexInput, "Ask Codex to do anything"); check("codex model", s.model, "GPT-6.1 Terra high")
check("codex header", Screen(tty: "t", text: "◦ Planning edits (1m 02s • esc to interrupt)\n› x\n  m · ~").verb, "Planning edits…")
let picker = Screen(tty: "t", text: "  Update Model Permissions\n› 1. Ask for approval (current)  Read and edit workspace files\n     with approval required\n  2. Approve for me              Only ask for actions\n  3. Full Access                 Use with caution\n  4. Read Only                   Read workspace files\n\n  enter select · esc back")
check("codex permissions", picker.menu?.options ?? [], ["Ask for approval (current)", "Approve for me", "Full Access", "Read Only"])
var info = Codex.Info()
Codex.parse(#"{"type":"turn_context","payload":{"approvals_reviewer":"user","active_permission_profile":{"id":":workspace"}}}"# + "\n" + #"{"type":"event_msg","payload":{"type":"token_count","rate_limits":{"primary":{"used_percent":2.0,"resets_at":5},"secondary":{"used_percent":0.0,"resets_at":9}}}}"#, &info)
var work = Codex.Info()
Codex.parse([#"{"type":"response_item","payload":{"type":"message","role":"user","content":[{"text":"explain my-shop"}]}}"#, #"{"type":"response_item","payload":{"type":"message","role":"assistant","content":[{"text":"**Sure.** Looking now"}]}}"#, #"{"type":"response_item","payload":{"type":"custom_tool_call","input":"await tools.exec_command({cmd:\"git status -sb\",workdir:\"/Users/x/Code/my-shop\"})"}}"#].joined(separator: "\n"), &work)
check("codex folder", work.folder, "my-shop"); check("codex doing", work.doing, "git status -sb")
check("codex mode", info.mode, "Ask for approval"); check("codex limits", info.limits, ["5h": [2, 5], "7d": [0, 9]])
check("codex running", Screen(tty: "t", text: "› do it\n• I'll check the tests first.\n• Running npm test\n  └ ok\n• Working (3s • esc to interrupt)\n› Ask\n  m · ~").activity, "Bash(npm test)")
check("codex exploring", Screen(tty: "t", text: "• Exploring\n  └ Read main.swift\n    Search useAuth in src\n• Working (3s • esc to interrupt)\n› Ask\n  m · ~").activity, "Search(useAuth in src)")
check("quick", Screen.quick("a (b)\n✽ Incubating… (2m 40s · ↓ 8.5k tokens)\n\(rule)\n❯ \n\(rule)\n x").info, "2m 40s · ↓ 8.5k tokens")
check("codex working", s.verb, "Working…"); check("codex time", s.info, "12s"); check("codex box isn't a menu", s.menu, nil)

// Switching modes, against Claude Code's own ⇧⇥ order.
func tap(_ mode: String, _ cycle: [String], _ missing: inout Set<String>) -> String {
    var walk = ModeWalk(from: mode, missing: missing), now = mode
    while walk.shouldPress(at: now) { now = cycle[(cycle.firstIndex(of: now)! + 1) % cycle.count] }
    missing = walk.missing
    return now
}
func round(_ cycle: [String]) -> [String] {
    var missing = Set<String>(), mode = "plan", seen: [String] = []
    for _ in 0..<(cycle.count * 2) { mode = tap(mode, cycle, &missing); seen.append(mode) }
    return seen
}
let up = ["default", "acceptEdits", "auto", "bypassPermissions", "plan"]
check("every mode, in order", round(["default", "acceptEdits", "plan", "bypassPermissions", "auto"]), up + up)
let noBypass = ["default", "acceptEdits", "auto", "plan"]
check("without bypass", round(["default", "acceptEdits", "plan", "auto"]), noBypass + noBypass)
check("without auto and bypass", round(["default", "acceptEdits", "plan"]), ["default", "acceptEdits", "plan", "default", "acceptEdits", "plan"])
check("codex edits", Screen.action("Edited src/a.ts (+3 -1)"), "Edit(src/a.ts)")
check("codex talks", Screen(tty: "t", text: "› yo\n• Hey! What can I help you with?\n• Working (3s • esc to interrupt)\n› Ask\n  m · ~").activity, nil as String?)
check("codex old work", Screen(tty: "t", text: "• Ran ls\n› next thing\n• Sure.\n• Let me think\n  about it\n\n• Working (3s • esc to interrupt)\n› Ask\n  m · ~").activity, nil as String?)
let full = Screen(tty: "t", text: """
• Permission s
               Enable full access?
• Permission s  When Codex runs with full access, it can edit any file on your
               computer and run commands with network, without your approval.
• Permission s
• Permission s› 1. Yes, continue anyway  Apply full access for this session
                2. Cancel                Go back without enabling full access
• Permission s
                enter select · esc back
• Permission selection requested: Full Access


› Ask Codex to do anything

  GPT-6.1 Terra high · ~ · Review my-shop
""")
check("codex full access", full.menu?.options, ["Yes, continue anyway", "Cancel"]); check("codex full access asked", Codex.asksFullAccess(full), true)
check("codex thread", Screen(tty: "t", text: "• Hi\n› Ask Codex to do anything\n  GPT-6.1 Terra high · ~ · Review my-shop\n  ← for agents · ? for shortcuts").thread, "Review my-shop")
check("project of a file", Agents.project(FileManager.default.currentDirectoryPath + "/Sources/main.swift"), (FileManager.default.currentDirectoryPath as NSString).lastPathComponent); check("no project", Agents.project("~/.claude/settings.json"), nil as String?)
do {
    // Two in the same folder; the second one was used first, so its file is older.
    let t0 = Date(timeIntervalSince1970: 1_000_000), at = { (n: Double) in t0.addingTimeInterval(n) }
    let two: [(tty: String, start: Date, title: String?)] = [("a", at(0), nil), ("b", at(11), nil)]
    check("codex: only b used", Codex.match(two, [(at(12), at(300), nil)]), ["b": 0])
    check("codex: both used", Codex.match(two, [(at(2), at(900), nil), (at(12), at(300), nil)]), ["a": 0, "b": 1])
    check("codex: /new in a", Codex.match([("a", at(0), "Fix"), ("b", at(11), nil)], [(at(700), at(900), "Fix"), (at(12), at(300), "Demo")]), ["a": 0, "b": 1])
    check("codex: unsure", Codex.match(two, [(at(700), at(900), "Fix")]), [:])
    check("codex: resumed alone", Codex.match([("a", at(0), nil)], [(at(-900), at(20), "Old")]), ["a": 0])
}
check("fit words", Session.fit("Check the code and the tests again", 20), "Check the code")
check("fit exact", Session.fit("Fixed the login form.", 21), "Fixed the login form.")
check("fit file", Session.fit("VeryLongComponentName.swift", 15), "VeryLon…e.swift")
check("request", Session.request("the number should stick out. make sure the rest is good"), "Number should stick out")
check("request filler", Session.request("okay can u look at it and give me a rundown pls"), "Look at it and give me a rundown")
check("request second", Session.request("yo. fix the login page"), "Fix the login page"); check("request none", Session.request("ok so?"), nil as String?)
check("about cat", Session.about("Bash(cat Sources/build.sh | head -5)"), "build.sh"); check("about rg", Session.about("rg -n \"login form\" src"), "login form")
check("about read", Session.about("Read(main.swift)"), "main.swift"); check("about words", Session.about("Run the tests"), "Run the tests")
check("asked typed", Agents.asked(in: Data(#"{"type":"user","promptSource":"typed","message":{"role":"user","content":"fix the login page"}}"#.utf8)), "Fix the login page")
check("asked queued", Agents.asked(in: Data(#"{"type":"attachment","attachment":{"type":"queued_command","prompt":"the number looks ugly really"}}"#.utf8)), "Number looks ugly really")
check("asked quoted", Agents.asked(in: Data(#"{"type":"assistant","message":{"content":"about \"promptSource\" in files"}}"#.utf8)), nil as String?)
print(failed == 0 ? "all tests passed" : "\(failed) failed"); exit(failed == 0 ? 0 : 1)
