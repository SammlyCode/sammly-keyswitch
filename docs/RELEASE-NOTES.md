# Sammly KeySwitch · 1 — Release Notes

## Overview

Sammly KeySwitch v1 is a free, open-source, offline-first bidirectional Arabic ↔ English keyboard-layout correction utility offered by [Sammly Business Solutions | صمملي لحلول الأعمال التقنية](https://sammly.com).

## macOS (v1 — Verified on Apple Silicon)

- **Automatic correction on Space (Primary mode):** Detects accidental Arabic-on-English (`hgsghl ` → `السلام `) and English-on-Arabic (`اثممخ ` → `hello `) typing after pressing Space, verifies actual text replacement in the editor, and switches the active keyboard layout (`ArabicPC` / `ABC`) when enabled.
- **Manual correction (`Control + Option + L`):** Converts explicitly selected single-language text across editors (`w` → `ص`, `hgsghl ugd;l` → `السلام عليكم`).
- **Offline bilingual detection:** Combines `shared/auto-words.json`, structural guards (protecting URLs, emails, paths, CamelCase, `ALL_CAPS`, numbers, code/tech tokens, and `Enter` keystrokes), and macOS offline `NSSpellChecker` (`en` + `ar`) with completion frequency ranking.
- **Verified app compatibility (Apple Silicon `arm64`, macOS 27.0.1):**
  - TextEdit (Rich Text and Plain Text)
  - Google Chrome (`<input type="text">`, `<textarea>`, `contenteditable`, ProseMirror, and live ChatGPT composer without submitting; Omnibox and password fields protected)
  - Safari (`<input type="text">`, `<textarea>`, `contenteditable`)
  - Stickies (native Cocoa text view)
- **Browser & clipboard safety:** Supports Chromium/WebKit non-breaking spaces (`U+00A0`), multi-paragraph `AXTextMarker` boundaries, and guarded clipboard restoration (preserving plain text and HTML/RTF while skipping concealed/transient/promised items).
- **Packaging & signing:** Universal binary (`arm64` + `x86_64` compiled and `lipo`-verified; Intel `x86_64` runtime was not tested on Intel hardware), signed with Developer ID (`GDPAL5493N`), Hardened Runtime, and secure timestamp (`SMAppService` Launch at Login and fresh-install onboarding defaults verified). Unnotarized because Apple Developer membership is expired; use System Settings → Privacy & Security → *Open Anyway* after verifying SHA-256.

## Windows (v1 — Verified on `x64` and `ARM64` via Interactive CI)

- **Automatic correction on Space + Manual `Ctrl + Alt + L`:** Full parity across Windows UI Automation (`TextPattern` and `ValuePattern` verification fallback), `WH_KEYBOARD_LL` (filtering self-injected events via `OurExtraInfoTag`), automatic keyboard layout switching (`WM_INPUTLANGCHANGEREQUEST`), and guarded clipboard paste for Chromium/Edge browsers (with `VK_LSHIFT` + `Left` hardware-scancode-free fallback selection for `contenteditable`).
- **First-run onboarding & clean uninstall:** Preselected `Start with Windows` consent dialog, `HKCU\Software\Sammly\KeySwitch` settings, and silent Inno Setup + Portable ZIP builds for both `win-x64` (`windows-2025`) and `win-arm64` (`windows-11-arm`).
- **Packaging disclosure:** Windows `.exe` installers and `.zip` portable packages are unsigned; verify SHA-256 checksums before running.
