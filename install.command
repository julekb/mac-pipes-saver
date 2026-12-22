#!/bin/bash
# Builds Conduit.saver and installs it for the current user.
set -euo pipefail
cd "$(dirname "$0")"

if [ "$(uname)" != Darwin ]; then echo "Run this on a Mac."; exit 1; fi
if ! xcode-select -p >/dev/null 2>&1; then
  echo "Apple's free Command Line Tools are needed. Accept the installer that opens, then run this again."
  xcode-select --install || true
  exit 1
fi

saver=build/Conduit.saver
rm -rf build
mkdir -p "$saver/Contents/MacOS"
cp Info.plist "$saver/Contents/Info.plist"
sdk="$(xcrun --sdk macosx --show-sdk-path)"

for arch in arm64 x86_64; do
  echo "Building for $arch..."
  xcrun swiftc -O -swift-version 5 -sdk "$sdk" -target "$arch-apple-macos12.0" \
    -module-name Conduit -emit-library -o "build/Conduit-$arch" Sources/*.swift \
    -framework AppKit -framework SceneKit -framework ScreenSaver
done
xcrun lipo -create build/Conduit-arm64 build/Conduit-x86_64 -output "$saver/Contents/MacOS/Conduit"
codesign --force --sign - "$saver"

dest="$HOME/Library/Screen Savers"
mkdir -p "$dest"
rm -rf "$dest/Conduit.saver"
cp -R "$saver" "$dest/"
killall legacyScreenSaver 2>/dev/null || true
echo "Installed. Open System Settings > Screen Saver and choose Conduit."
