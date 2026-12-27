#!/usr/bin/env python3
"""Shows sample states on the Touch Bar without Claude, on a separate socket. Presses no keys.
Usage: ./demo.py [folder]   With a folder, also saves a Touch Bar screenshot of each state there."""
import json, os, subprocess, sys, tempfile, time
macos = os.path.expanduser("~/Library/Caches/ClaudeBar/ClaudeBar.app/Contents/MacOS/")
shots = sys.argv[1] if len(sys.argv) > 1 else None
env = dict(os.environ, CLAUDEBAR_SOCK=tempfile.mkdtemp(dir="/tmp") + "/s")
app = subprocess.Popen([macos + "ClaudeBar", "--demo"], env=env); 
for _ in range(100):
    if os.path.exists(env["CLAUDEBAR_SOCK"]): break
    time.sleep(0.1)
else: sys.exit("ClaudeBar didn't start")
time.sleep(0.3)
MODE = "default"
def ev(name, sid="demo", dir="shop", by="hook", **k):
    d = dict(session_id=sid, cwd="/x/" + dir, hook_event_name=name, permission_mode=MODE, **k)
    t = time.time(); r = subprocess.run([macos + "claudebar-hook", by], input=json.dumps(d).encode(), env=env, capture_output=True)
    assert r.returncode == 0 and not r.stdout, r
    return time.time() - t
def usage(five, week, by="status"):
    w = lambda p, h: dict(used_percentage=p, resets_at=time.time() + h * 3600)
    r = subprocess.run([macos + "claudebar-hook", by], input=json.dumps(dict(session_id="demo", cwd="/x/shop", rate_limits=dict(five_hour=w(five, 1.72), seven_day=w(week, 90)))).encode(), env=env, capture_output=True)
    assert r.returncode == 0 and not r.stdout, r
def snap(n):
    time.sleep(1.4)
    if shots: subprocess.run(["screencapture", "-x", "-b", f"{shots}/{n}.png"])
    assert app.poll() is None, "ClaudeBar crashed"
T = lambda tool, **i: dict(tool_name=tool, tool_input=i)
RULE = "─" * 60
def screen(status="", menu=None, mode="⏵⏵ auto mode on"):
    """What the terminal would show. The app reads it the same way as the real one."""
    text = menu + "\n\n Esc to cancel · Tab to amend" if menu else f"{status}\n{RULE}\n❯ \n{RULE}\n  {mode} (shift+tab to cycle)"
    open(env["CLAUDEBAR_SOCK"] + ".screen", "w").write("...\n" + text + "\n")
try:
    ts = [ev("SessionStart")]; screen(mode="⏸ manual mode on"); usage(38, 19); snap("01_ready"); screen(mode="⏸ plan mode on"); snap("01b_plan"); screen(mode="⏵⏵ accept edits on"); snap("01c_edits")
    screen("✽ Incubating… (4s · ↓ 212 tokens)"); ts.append(ev("UserPromptSubmit")); snap("02_thinking")
    screen("✽ Incubating… (38s · ↓ 1.9k tokens · thinking)"); ts.append(ev("PreToolUse", **T("Edit", file_path="/x/src/LoginForm.tsx"))); snap("03_edit")
    ts.append(ev("PostToolUse", **T("Edit", file_path="/x/src/LoginForm.tsx")))
    screen("✻ Tinkering… (2m 40s · ↓ 8.5k tokens)")
    ts.append(ev("PreToolUse", **T("Bash", command="S=/tmp/x; for i in 1 2 3; do npm test; done", description="Run the test suite three times"))); snap("04_command")
    ev("PreToolUse", agent_id="sub", **T("Grep", pattern="subagent noise")); snap("05_slow_command_no_noise"); ev("PostToolUse", **T("Bash", command="npm test"))
    cmd = "npm install zod"; ev("PermissionRequest", **T("Bash", command=cmd))
    screen(menu=f" {cmd}\n Do you want to proceed?\n ❯ 1. Yes\n   2. Yes, and don't ask again for npm install commands\n   3. No"); snap("06_permission")
    open(env["CLAUDEBAR_SOCK"] + ".screen", "w").write(f"..\n Do you want to proceed?\n   1. Yes\n   2. Yes, and switch to auto mode\n   3. No\n  Send or clear your message to answer · ctrl+s to stash\n{RULE}\n❯ a draft\n{RULE}\n  ⏸ manual mode on\n"); time.sleep(3); snap("06b_with_draft")
    screen("✻ Tinkering… (3m 1s · ↓ 9k tokens)"); time.sleep(2.5); snap("07_answered_on_keyboard")
    cmd = "rm -rf node_modules dist && npm ci"; ev("PermissionRequest", **T("Bash", command=cmd)); screen(menu=f" {cmd}\n ❯ 1. Yes\n   2. No"); snap("08_risky")
    cmd = "curl -s https://api.example.com/v1/items?limit=100 | jq '.items[] | select(.active)' > active.json && node import.js active.json"
    ev("Interrupt"); ev("PermissionRequest", **T("Bash", command=cmd)); screen(menu=f" {cmd}\n ❯ 1. Yes\n   2. No"); snap("09_cut_off")
    ev("Interrupt"); ev("PreToolUse", **T("AskUserQuestion", questions=[dict(question="Which database should I use?", options=[dict(label="Postgres")])]))
    screen(menu=" Which database should I use?\n ❯ 1. Postgres\n      Solid default\n   2. SQLite\n      One file\n   3. Supabase"); snap("10_question")
    ev("PostToolUse", tool_name="AskUserQuestion", tool_input={}); ev("PermissionRequest", tool_name="ExitPlanMode", tool_input={})
    screen(menu=" Ready to code?\n ❯ 1. Yes, auto-accept edits\n   2. Yes, manually approve edits\n   3. No, keep planning"); snap("11_plan")
    ev("PostToolUse", tool_name="ExitPlanMode", tool_input={}); screen()
    ev("Stop", last_assistant_message="All set.\n\nWant me to run the installer?"); snap("12_yes_or_no")
    ev("Stop", last_assistant_message="**Fixed.** The login form keeps your email after an error.\n\nMore details."); usage(93, 40); MODE = "bypassPermissions"; screen(mode="⏵⏵ bypass permissions on"); snap("13_done"); snap("13b_rainbow_moves")
    ev("UserPromptSubmit", "a", "api", "codex"); ev("PermissionRequest", "b", "website", **T("Bash", command="git push")); ev("Stop", "c", "musicdownloader", "codex")
    screen("✶ Percolating… (12s · ↓ 640 tokens)"); ev("UserPromptSubmit"); ev("PreToolUse", **T("Read", file_path="/x/src/routes.ts")); snap("14_four_sessions")
    cx = lambda t: open(env["CLAUDEBAR_SOCK"] + ".screen", "w").write(t + "\n")
    cx("◦ Working (12s • esc to interrupt)\n› Ask Codex to do anything\n  GPT-6.1 Terra high · ~"); ev("UserPromptSubmit", "a", "api", "codex"); snap("14c_codex_working"); snap("14d_codex_light_moves")
    ev("PermissionRequest", "a", "api", "codex", **T("Bash", command="npm test")); cx("  Would you like to run the following command?\n  $ npm test\n› 1. Yes, proceed (y)\n  2. Yes, and don't ask again for commands that start with `npm test` (p)\n  3. No, and tell Codex what to do differently (esc)\n  Press enter to confirm or esc to cancel"); snap("14e_codex_asks")
    cx(""); ev("Stop", "a", "api", "codex"); ev("PreToolUse", **T("Read", file_path="/x/src/routes.ts"))
    ev("SessionStart", "e", "opsis-gui"); ev("SessionStart", "f", "brainrotmaker"); ev("PreToolUse", **T("Grep", pattern="useAuth")); snap("14b_six_sessions")
    ev("SessionEnd", "e"); ev("SessionEnd", "f"); os.remove(env["CLAUDEBAR_SOCK"] + ".screen"); ev("Front"); snap("15_plain_tab")
    print("event helper: avg %.0f ms, max %.0f ms" % (1000 * sum(ts) / len(ts), 1000 * max(ts)))
    print("app cpu/mem:", subprocess.run(["ps", "-o", "%cpu=,rss=", "-p", str(app.pid)], capture_output=True, text=True).stdout.strip())
finally:
    app.terminate()
