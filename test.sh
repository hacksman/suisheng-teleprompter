#!/bin/zsh
# 编译并运行不需要麦克风的测试。
set -eu
cd "$(dirname "$0")"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
swiftc -swift-version 5 Script.swift Tests/Follow.swift -o "$temp/suisheng-check"
"$temp/suisheng-check"
swiftc -swift-version 5 Model.swift Script.swift Voice.swift Shortcut.swift Tests/Receive.swift -o "$temp/suisheng-receive-test"
"$temp/suisheng-receive-test"
