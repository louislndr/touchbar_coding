#!/bin/zsh
# Checks that prompts and status lines are read correctly.
set -e
cd "$(dirname "$0")"
T=$(mktemp -d)
swiftc -swift-version 5 Sources/Screen.swift Sources/Modes.swift Sources/Agents.swift Sources/Session.swift Sources/Codex.swift Tests/main.swift -o "$T/tests"
"$T/tests"
