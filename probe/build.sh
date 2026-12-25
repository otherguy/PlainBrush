#!/bin/sh
# Builds SonicareProbe.app. macOS grants Bluetooth access per app, so a bare
# command-line tool inherits the (missing) permission of the terminal or agent.
set -eu
cd "$(dirname "$0")"
app=../.build/SonicareProbe.app
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
swiftc -swift-version 5 -O SonicareProbe.swift -o "$app/Contents/MacOS/sonicare-probe"
codesign --force --sign - "$app"
