#!/usr/bin/env python3
"""Adds or removes ClaudeBar in Claude Code's or Codex's settings.
Usage: hooks.py add|remove claude|codex HELPER [SETTINGS_FILE]
Everything else in the file is kept, in the same order, and a backup is saved first."""
import json, os, shutil, sys, time
action, agent, helper = sys.argv[1:4]
codex = agent == "codex"
default = "~/.codex/hooks.json" if codex else "~/.claude/settings.json"
path = os.path.realpath(sys.argv[4] if len(sys.argv) > 4 else os.path.expanduser(default))
if not os.path.isdir(os.path.dirname(path)) or (action == "remove" and not os.path.exists(path)): sys.exit()   # not set up
EVENTS = ["SessionStart", "SessionEnd", "UserPromptSubmit", "PreToolUse", "PermissionRequest", "PostToolUse", "PreCompact", "PostCompact", "Stop", "Interrupt"]
if not codex: EVENTS += ["PostToolUseFailure", "Notification", "StopFailure", "SubagentStart", "SubagentStop"]
text = open(path).read() if os.path.exists(path) else "{}"
d = json.loads(text)   # stops here, changing nothing, if the file isn't valid
before = json.dumps(d)
ours = lambda h: "claudebar-hook" in str(h.get("command", ""))
hooks = d.get("hooks", {})
for e in list(hooks):
    # Only touch our own entries: Codex remembers which hooks you trust by their position.
    for g in hooks[e]:
        if any(ours(h) for h in g.get("hooks", [])): g["hooks"] = [h for h in g["hooks"] if not ours(h)]
    hooks[e] = [g for g in hooks[e] if g.get("hooks") != []]
    if not hooks[e]: del hooks[e]
if ours(d.get("statusLine", {})): del d["statusLine"]
if action == "add":
    hook = {"type": "command", "command": f"'{helper}' codex", "timeout": 3} if codex else {"type": "command", "command": helper, "args": ["hook"], "timeout": 3}
    for e in EVENTS:
        hooks.setdefault(e, []).append({"hooks": [hook]})
if action == "add" and not codex:
    # The status line is where Claude Code gives the usage limits. It shows nothing in the terminal.
    if "statusLine" in d: print("You already have a status line, so it's kept. Usage won't show.")
    else: d["statusLine"] = {"type": "command", "command": f"'{helper}' status"}
if hooks: d["hooks"] = hooks
else: d.pop("hooks", None)
if json.dumps(d) == before: print("Nothing to change."); sys.exit()
if os.path.exists(path):
    b = f"{path}.claudebar-backup-{time.strftime('%Y%m%d-%H%M%S')}"; shutil.copy2(path, b); print("Backup:", b)
tmp = path + ".tmp"
with open(tmp, "w") as f: json.dump(d, f, indent=2, ensure_ascii=False); f.write("\n")
if os.path.exists(path): shutil.copymode(path, tmp)
os.replace(tmp, path); print("Updated:", path)
