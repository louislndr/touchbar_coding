#!/bin/zsh
# Shows every mascot animation on a local web page. Stop it with Ctrl+C.
set -e
cd "$(dirname "$0")"
DIR="$HOME/Library/Caches/ClaudeBar/gallery"; PORT=${1:-4747}
mkdir -p "$DIR"; cp gallery.html "$DIR/index.html"
"$HOME/Library/Caches/ClaudeBar/ClaudeBar.app/Contents/MacOS/ClaudeBar" --animations --export "$DIR"
echo "Open http://localhost:$PORT"
exec python3 -m http.server "$PORT" --bind 127.0.0.1 --directory "$DIR"
