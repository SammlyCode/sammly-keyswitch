#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ $(uname -s) == Darwin ]] || { echo 'Run on macOS.'; exit 1; }
xcode-select -p >/dev/null 2>&1 || { xcode-select --install; echo 'Finish installing Command Line Tools, then rerun this script.'; exit 1; }
# Build locally only. Publishing requires a separate explicit command.
if [[ -e dist/Sammly-KeySwitch-1-macOS-Universal.dmg ]]; then
  echo 'Existing local DMG found. Move dist aside before rebuilding; source has not been pushed.' >&2; exit 1
fi
bash scripts/build-macos.sh
open dist/Sammly-KeySwitch-1-macOS-Universal.dmg
echo "Local QA build only. Replace the installed app in Applications, enable Auto Correct, and test TextEdit/Chrome before source publication."
