#!/bin/zsh
set -eu
cd "$(dirname "$0")"
out="${1:-$PWD/build/随声提词.app}"
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
mkdir -p "$temp/AppIcon.iconset"
swift Tools/Icon.swift "$temp/AppIcon.iconset"
iconutil -c icns "$temp/AppIcon.iconset" -o "$temp/AppIcon.icns"
swiftc -swift-version 5 -O -whole-module-optimization -target arm64-apple-macosx26.0 ./*.swift -o "$temp/SuiShengCue"
mkdir -p "$out/Contents/MacOS" "$out/Contents/Resources"
cp Info.plist "$out/Contents/Info.plist"
cp "$temp/AppIcon.icns" "$out/Contents/Resources/"
cp "$temp/SuiShengCue" "$out/Contents/MacOS/"
codesign --force --sign - --identifier local.koubo.SuiShengCue "$out"
codesign --verify --strict "$out"
