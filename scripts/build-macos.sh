#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "$(uname -s)" == Darwin ]] || { echo 'A Mac with Xcode Command Line Tools is required.' >&2; exit 1; }
xcode-select -p >/dev/null || { echo 'Run xcode-select --install first.' >&2; exit 1; }
if [[ -n "${MACOS_NOTARY_PROFILE:-}" && -z "${MACOS_SIGN_IDENTITY:-}" ]]; then echo 'Notarization requires a Developer ID Application identity.' >&2; exit 1; fi
if [[ -n "${MACOS_NOTARY_PROFILE:-}" && "${MACOS_SIGN_IDENTITY:-}" != 'Developer ID Application:'* ]]; then echo 'Notarization requires a Developer ID Application signing identity.' >&2; exit 1; fi
bash scripts/fetch-branding.sh
mkdir -p dist
work=$(mktemp -d "${TMPDIR:-/tmp}/sammly-keyswitch.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
app="$work/stage/Sammly KeySwitch.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$work/AppIcon.iconset"
cp macos/Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
cp shared/layout.json shared/auto-words.json assets/menu-bar-template.png "$app/Contents/Resources/"
if [[ -f assets/sammly-logo.png ]]; then cp assets/sammly-logo.png "$app/Contents/Resources/"; fi
for size in 16 32 128 256 512; do
  sips -z "$size" "$size" assets/icon-1024.png --out "$work/AppIcon.iconset/icon_${size}x${size}.png" >/dev/null
  doubled=$((size*2)); sips -z "$doubled" "$doubled" assets/icon-1024.png --out "$work/AppIcon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$work/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
xcrun swiftc macos/Converter.swift macos/AutoCorrection.swift macos/AppPreferences.swift tests/main.swift -o "$work/converter-tests"
"$work/converter-tests" shared/layout.json tests/cases.json shared/auto-words.json tests/auto-cases.json
sdk=$(xcrun --sdk macosx --show-sdk-path)
for arch in arm64 x86_64; do
  xcrun swiftc -O -target "${arch}-apple-macosx13.0" -sdk "$sdk" macos/Converter.swift macos/AutoCorrection.swift macos/AppPreferences.swift macos/InputSourceManager.swift macos/AccessibilityBridge.swift macos/ClipboardManager.swift macos/main.swift -framework AppKit -framework ApplicationServices -framework Carbon -framework ServiceManagement -o "$work/$arch"
done
xcrun lipo -create "$work/arm64" "$work/x86_64" -output "$app/Contents/MacOS/SammlyKeySwitch"
# lipo requires the input file before the variable-length architecture list.
xcrun lipo "$app/Contents/MacOS/SammlyKeySwitch" -verify_arch arm64 x86_64
xcrun lipo "$app/Contents/MacOS/SammlyKeySwitch" -archs
if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then
  codesign --force --options runtime --timestamp --sign "$MACOS_SIGN_IDENTITY" "$app"
else
  codesign --force --sign - "$app"
  echo 'WARNING: ad-hoc local test build; NOT trusted for public distribution.' >&2
fi
codesign --verify --strict --verbose=2 "$app"
ln -s /Applications "$work/stage/Applications"
dmg="$PWD/dist/Sammly-KeySwitch-1-macOS-Universal.dmg"
[[ ! -e "$dmg" ]] || { echo "Output already exists: $dmg. Move it before rebuilding." >&2; exit 1; }
hdiutil create -volname 'Sammly KeySwitch 1' -srcfolder "$work/stage" -format UDZO "$dmg"
if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then codesign --sign "$MACOS_SIGN_IDENTITY" --timestamp "$dmg"; fi
if [[ -n "${MACOS_NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "$dmg" --keychain-profile "$MACOS_NOTARY_PROFILE" --wait
  xcrun stapler staple "$dmg"
  xcrun stapler validate "$dmg"
  spctl -a -t open --context context:primary-signature -v "$dmg"
else
  echo 'Not notarized: keep this DMG for testing.' >&2
fi
hdiutil verify "$dmg"
(cd dist && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")
echo "Built: $dmg"
