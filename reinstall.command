#!/bin/bash
# Gets the latest version, then rebuilds and replaces pipes-mac-saver. Saved options are kept.
set -euo pipefail

# In a function so bash reads it all first: the update below may change this file.
main() {
  cd "$(dirname "$0")"
  if [ "$(uname)" != Darwin ]; then echo "Run this on a Mac."; exit 1; fi

  if [ -d .git ]; then
    echo "Getting the latest version..."
    git pull --ff-only || echo "Couldn't update, so reinstalling the version in this folder."
  fi

  # The installed copy is only replaced once the new one has built.
  bash ./install.command

  # System Settings keeps the old version loaded until it quits.
  killall "System Settings" 2>/dev/null || killall "System Preferences" 2>/dev/null || true
  echo "Reinstalled."
  exit 0
}
main "$@"
