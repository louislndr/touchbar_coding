#!/bin/zsh
# Usage: ./install.sh [--built]
# Builds Touch Bar Coding, installs it in ~/Applications and connects it to Claude Code and Codex.
set -e
cd "$(dirname "$0")"
[[ "$1" == --built ]] || ./build.sh       # --built: install the last build as it is
mkdir -p ~/Applications
pkill -x ClaudeBar 2>/dev/null || true
rm -rf ~/Applications/ClaudeBar.app
ditto ~/Library/Caches/ClaudeBar/ClaudeBar.app ~/Applications/ClaudeBar.app
HELPER="$HOME/Applications/ClaudeBar.app/Contents/MacOS/claudebar-hook"
python3 hooks.py add claude "$HELPER"
python3 hooks.py remove codex "$HELPER"      # older versions added some; Codex is read from its screen and files
open -g ~/Applications/ClaudeBar.app
echo "Installed. Allow Touch Bar Coding (or ClaudeBar) in System Settings > Privacy & Security > Accessibility."
echo "Then restart Claude Code."
