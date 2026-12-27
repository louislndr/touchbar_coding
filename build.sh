#!/bin/zsh
# Builds ~/Library/Caches/ClaudeBar/ClaudeBar.app. Not in this folder, because iCloud tags files in
# Documents and codesign refuses them.
set -e
cd "$(dirname "$0")"
APP="$HOME/Library/Caches/ClaudeBar/ClaudeBar.app"
rm -rf "$APP"; mkdir -p "$APP/Contents/MacOS"
cp Info.plist "$APP/Contents/"
swiftc -O -swift-version 5 Hook/main.swift -o "$APP/Contents/MacOS/claudebar-hook"
swiftc -O -swift-version 5 -import-objc-header Sources/Bridging.h Sources/*.swift -framework AppKit -framework QuartzCore -o "$APP/Contents/MacOS/ClaudeBar"
# With a developer certificate, macOS keeps the app's permissions when it's rebuilt. Replaced ones are
# skipped: they still look valid in the keychain, but macOS deletes apps signed with them.
ID=-; PEM=$(mktemp)
for h in $(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2}'); do
  security find-certificate -a -c "Apple Development" -Z -p | awk -v h=$h '/SHA-1 hash/ {p = ($3 == h)} p && /BEGIN/, /END/' > "$PEM"
  if security verify-cert -c "$PEM" -p codeSign -R ocsp -R require >/dev/null 2>&1; then ID=$h; break; fi
done
rm -f "$PEM"
codesign --force --sign "$ID" "$APP/Contents/MacOS/claudebar-hook"
codesign --force --sign "$ID" "$APP"
echo "Built $APP"
