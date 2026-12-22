#!/bin/bash
# Removes pipes-mac-saver and its saved options for the current user.
set -euo pipefail
shopt -s nullglob

if [ "$(uname)" != Darwin ]; then echo "Run this on a Mac."; exit 1; fi

removed=no
# Conduit was this screensaver's earlier name.
for saver in "$HOME/Library/Screen Savers/"{pipes-mac-saver,Conduit}.saver; do
  if [ -e "$saver" ]; then
    rm -rf "$saver"
    echo "Removed $saver"
    removed=yes
  fi
done

# macOS keeps screensaver options in one of these two places, depending on its version.
for prefs in "$HOME/Library/Preferences/ByHost" \
  "$HOME/Library/Containers/com.apple.ScreenSaver.Engine.legacyScreenSaver/Data/Library/Preferences/ByHost"; do
  for file in "$prefs"/local.pipes-mac-saver.*plist "$prefs"/local.conduit.screensaver.*plist; do
    rm -f "$file" 2>/dev/null || echo "Couldn't remove saved options: $file"
  done
done

killall legacyScreenSaver 2>/dev/null || true
if [ "$removed" = yes ]; then
  echo "Uninstalled. Choose another screensaver in System Settings > Screen Saver."
else
  echo "pipes-mac-saver was not installed."
fi
