#!/bin/zsh
# Disconnects Touch Bar Coding from Claude Code and Codex, and removes the app.
set -e
cd "$(dirname "$0")"
python3 hooks.py remove claude -
python3 hooks.py remove codex -
pkill -x ClaudeBar 2>/dev/null || true
rm -rf ~/Applications/ClaudeBar.app ~/Library/Application\ Support/ClaudeBar ~/Library/Caches/ClaudeBar
echo "Removed."
