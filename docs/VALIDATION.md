# Validation Report — Sammly KeySwitch v1 (macOS Repair & Release Readiness)

## Summary

- **Platform verified:** Apple Silicon (`arm64`) MacBook Pro M2 Pro running macOS 27.0.1 (`Build 26A434`).
- **Bundle & Version:** `com.sammly.keyswitch`, version `1` (`CFBundleVersion = 1`, `CFBundleShortVersionString = 1.0.0`).
- **Architecture:** Universal binary (`x86_64` + `arm64`, `lipo`-verified). Note: live GUI runtime verification was executed on Apple Silicon (`arm64`); Intel (`x86_64`) hardware runtime was not tested.
- **Signing & Parity:** Signed with `Developer ID Application: Osama Ali (GDPAL5493N)`, Hardened Runtime (`flags=0x10000(runtime)`), secure timestamps (App: `2 Dec 2026 at 5:34:30 PM`, `CDHash=e6e0d911b8724105f27412d8927a1003c42e6e56`; DMG: `2 Dec 2026 at 5:34:35 PM`, `CDHash=282e5a7a518d6d6d718973ee5be64a78dd48e4ce`), Designated Requirement anchored to `identifier "com.sammly.keyswitch"` and `subject.OU = GDPAL5493N`. `diff -qr` and SHA-256 (`4ff5df989538fb735257f3dd5e4c66d728115ad6d11bb77538a92c064d9d12c4`) confirm the `.app` inside `Sammly-KeySwitch-1-macOS-Universal.dmg` is byte-for-byte identical to the installed & GUI-tested `/Applications/Sammly KeySwitch.app`.
- **TCC Persistence & Launch at Login Verified:** Rebuilding and reinstalling a new Developer ID–signed build (`CDHash` `87a6fe86...` → `e6e0d911...`) retained `Accessibility: allowed` automatically without requiring a permission reset. Toggling Launch at Login updated macOS Background Task Management (`sfltool dumpbtm`) cleanly (`[enabled, allowed, notified]` Gen 1 → `[disabled, allowed, notified]` Gen 2 → `[enabled, allowed, notified]` Gen 3).
- **Notarization status:** Notarization-ready (`codesign --verify --strict --deep` passes on both app and DMG; `spctl` reports `Unnotarized Developer ID` / `origin=Developer ID Application: Osama Ali (GDPAL5493N)`). Cloud notarization and stapling (`xcrun notarytool` + `xcrun stapler`) could not be completed because no `notarytool` keychain profile (`MACOS_NOTARY_PROFILE`) is configured on this machine.
- **Windows:** Manual implementation (`windows/`) retained intact and compatible with `shared/layout.json`; Windows Auto Correct is not implemented or advertised, and Windows runtime was not tested in this pass.

## Root Causes Identified & Fixed

1. **Ad-hoc signing invalidating Accessibility TCC:** Previous builds used `codesign --sign -`, binding TCC to per-build `cdhash` requirements. Developer ID signing (`MACOS_SIGN_IDENTITY`) stabilizes the Designated Requirement via Team ID (`GDPAL5493N`).
2. **Browser `contenteditable` Non-Breaking Space (`U+00A0`):** Chrome/Chromium and Safari `contenteditable` editors emit `\u{00A0}` instead of `" "` (`U+0020`) at block end and normalize pasted trailing spaces back to `\u{00A0}`, breaking both trailing-space detection and replacement verification. Fixed in `AutoCorrection.isSpaceBoundary` and `AccessibilityBridge.normalizeSpaces`.
3. **Multi-paragraph `contenteditable` / ChatGPT ProseMirror boundary omission:** Chromium's `AXStringForRange` omits `\n` between `<p>` blocks, concatenating the previous paragraph's last word with the current word. Fixed via `AccessibilityBridge.paragraphTail` using public `AXTextMarker` APIs (`AXTextMarkerRangeCopyStartMarker`, `AXTextMarkerRangeCreate`, `AXParagraphTextMarkerRangeForTextMarker`, `AXStringForTextMarkerRange`).
4. **Incorrect Arabic Input Source ID:** `selectLayout` targeted `com.apple.keylayout.Arabic-PC` (with hyphen) instead of macOS's `com.apple.keylayout.ArabicPC`. Fixed in `InputSourceManager.swift` with dynamic language-matching fallback.
5. **Overly restrictive clipboard snapshot:** `snapshotClipboard(automaticOnly: true)` rejected clipboards carrying standard `public.html`/`public.rtf` formats. Replaced by `ClipboardManager` preserving materialized items up to 2 MB (auto) / 16 MB (manual) while still rejecting concealed/transient/promised items and checking `changeCount` for concurrent modifications.
6. **`AXUIElementCreateSystemWide()` `-25204` (`kAXErrorCannotComplete`) & silent AX write no-ops:** Switched primary focus lookup to `AXUIElementCreateApplication(pid)` with `SystemWide` fallback, enabled web-area `<input type="text">` while blocking Omnibox/Safari address bars, verified actual text mutation on both direct AX and paste paths, and switched boundary monitoring to `.keyDown` with invalidation on navigation/editing keys and focus changes.
7. **Conservative offline language detection:** Upgraded `AutoCorrection.swift` with `NSSpellChecker.shared` (`en` + `ar`) + completion frequency ranking, expanded Arabic-layout key coverage (`.;',./\`` and shifted Alef keys `H,Y,N,G,T,B`), and structural guards against URLs, emails, paths, CamelCase, `ALL_CAPS`, and tech/code tokens.

## Automated Unit & Regression Tests

- `23` converter tests passed (`Converter.swift` + `tests/cases.json`).
- `64` automatic detection tests passed (`AutoCorrection.swift` + `tests/auto-cases.json`, covering bidirectional conversion, `\u{00A0}`, ProseMirror-style newlines, URLs, code identifiers, and protected tokens).
- `1006` known-word protection checks passed (`shared/auto-words.json`).

## Observed Real-World GUI Validation (Installed Developer ID Build)

All tests executed directly against `/Applications/Sammly KeySwitch.app`:

- **TextEdit Rich Text:** Auto EN→AR (`hgsghl ` → `السلام `, switches to `ArabicPC`), Auto AR→EN (`اثممخ ` → `hello `, switches to `ABC`), Manual `Control + Option + L` (`hgsghl ugd;l` → `السلام عليكم`) — **PASS**.
- **TextEdit Plain Text:** Auto EN→AR (`hgsghl ` → `السلام `, `ugd;l ` → `عليكم `, `lpl] ` → `محمد `), Auto AR→EN (`اثممخ ` → `hello `, `اخص ` → `how `, `غخع ` → `you `), Manual (`w` → `ص`, `hgsghl ugd;l` → `السلام عليكم`), `Cmd+Z` Undo, Auto OFF toggle, Rapid Typing, valid-word/URL/code/Enter protections — **PASS**.
- **Google Chrome:** `<input type="text">`, `<textarea>`, `<div contenteditable="true">`, and multi-paragraph ProseMirror (`pm-editor`) — Auto EN→AR, Auto AR→EN (`اثممخ`, `اخص`), Manual (`hgsghl ugd;l` → `السلام عليكم`), Enter NOT intercepted, `<input type="password">` protected, Omnibox URL bar protected — **PASS**.
- **Live ChatGPT (`https://chatgpt.com` in Chrome, no submit):** Auto EN→AR (`hgsghl ` → `السلام `), Auto AR→EN (`اثممخ ` → `hello `, `اخص ` → `how `), Manual (`hgsghl ugd;l` → `السلام عليكم`) — **PASS**.
- **Safari:** `<input type="text">`, `<textarea>`, `<div contenteditable="true">` — Auto EN→AR, Auto AR→EN (`اثممخ`), Manual (`hgsghl ugd;l` → `السلام عليكم`) — **PASS**.
- **Stickies:** Native Cocoa text view Auto EN→AR (`hgsghl ` → `السلام `), Auto AR→EN (`اثممخ ` → `hello `) — **PASS**.
- **Clipboard Preservation:** Plain-text (`SAVED_CLIPBOARD_TOKEN_987`) and rich HTML+text (`SAVED_HTML_PLAIN_456` + `<b>SAVED_HTML_PLAIN_456</b>`) preserved intact across Chrome paste replacements — **PASS**.

## Branding Verification

`bash scripts/fetch-branding.sh` and SHA-256 checksums across all 16 files under `assets/` verified unchanged byte-for-byte.
