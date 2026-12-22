#!/bin/bash
# Builds pipes-mac-saver.saver and installs it for the current user.
set -euo pipefail
cd "$(dirname "$0")"

if [ "$(uname)" != Darwin ]; then echo "Run this on a Mac."; exit 1; fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Apple's free Command Line Tools are needed. Accept the installer that opens, then run this again."
  xcode-select --install || true
  exit 1
fi

saver=build/pipes-mac-saver.saver
rm -rf build
mkdir -p "$saver/Contents/MacOS"
cp Info.plist "$saver/Contents/Info.plist"
sdk="$(xcrun --sdk macosx --show-sdk-path)"

# Build only for this Mac's own chip: newer Command Line Tools lack the Intel libraries.
# Ask the hardware, as `uname -m` says x86_64 in a Terminal running under Rosetta.
if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || true)" = 1 ]; then arch=arm64; else arch=x86_64; fi
echo "Building for $arch..."
xcrun swiftc -O -swift-version 5 -sdk "$sdk" -target "$arch-apple-macos12.0" \
  -module-name PipesMacSaver -emit-library -o "$saver/Contents/MacOS/pipes-mac-saver" Sources/*.swift \
  -framework AppKit -framework SceneKit -framework ScreenSaver
codesign --force --sign - "$saver"

dest="$HOME/Library/Screen Savers"
mkdir -p "$dest"
rm -rf "$dest/pipes-mac-saver.saver"
rm -rf "$dest/Conduit.saver" # this screensaver's earlier name
cp -R "$saver" "$dest/"
killall legacyScreenSaver 2>/dev/null || true
echo "Installed. Quit System Settings if it is open, so it loads this version. Then open System Settings > Screen Saver and choose pipes-mac-saver."
