# Validation Report — Sammly KeySwitch v1 (macOS Repair & Release Readiness)

## Summary

- **Platform verified:** Apple Silicon (`arm64`) MacBook Pro M2 Pro running macOS 27.0.1 (`Build 26A434`).
- **Bundle & Version:** `com.sammly.keyswitch`, version `1` (`CFBundleVersion = 1`, `CFBundleShortVersionString = 1.0.0`).
- **Architecture:** Universal binary (`x86_64` + `arm64`, `lipo`-verified). Note: live GUI runtime verification was executed on Apple Silicon (`arm64`); Intel (`x86_64`) hardware runtime was not tested.
- **Signing & Parity:** Signed with `Developer ID Application: Osama Ali (GDPAL5493N)`, Hardened Runtime (`flags=0x10000(runtime)`), secure timestamps (App: `5 Dec 2026 at 7:51:52 PM`, `CDHash=b84d3893cca469ccdabe64fbfb83249d53aed4d2`; DMG: `5 Dec 2026 at 7:51:58 PM`, `CDHash=7eda02ed413fc6007aa757a3d7d1b3041cb6515a`, DMG SHA-256: `29ac337aa70a6eeedde8eeb0b287dea2c8e9c007b8e20f6a534e9be3e62a9e63`), Designated Requirement anchored to `identifier "com.sammly.keyswitch"` and `subject.OU = GDPAL5493N`. `diff -qr` confirmed the `.app` inside `Sammly-KeySwitch-1-macOS-Universal.dmg` is byte-for-byte identical to `/Applications/Sammly KeySwitch.app`.
- **Onboarding, Preferences & TCC Persistence:** Fresh installs default to Enabled ON, Auto Correct ON, Switch keyboard ON, Browser compatibility ON, and Launch at login preselected ON with explicit first-run consent; existing user preferences (`autoCorrectV1 = 1`, `onboardingDoneV1 = 1`) survived reinstall, Accessibility authorization survived rebuild automatically (`Ready · جاهز`, `Monitor: waiting for Space`), and toggling Launch at Login updated macOS Background Task Management (`sfltool dumpbtm`) cleanly.
- **Notarization status:** Signed but **unnotarized** (`codesign --verify --strict --deep` passes; `spctl` reports `Unnotarized Developer ID` / `origin=Developer ID Application: Osama Ali (GDPAL5493N)`). Apple Developer membership has expired; users install via official System Settings → Privacy & Security → *Open Anyway* after verifying SHA-256.
- **Windows (`win-x64` and `win-arm64`, unsigned):** Full Auto Correct + Manual `Ctrl + Alt + L` + layout switching + browser compatibility + first-run onboarding parity implemented in `windows/` and validated in GitHub Actions CI (`SammlyCode/sammly-keyswitch`). Run `47558452897` (`85ab90a`) passed **22 / 22** interactive UIA GUI checks on `windows-2025` (x64) across Notepad, Microsoft Edge, Google Chrome, layout switching, rapid typing, password protection, and clipboard preservation. A targeted follow-up verification on `windows-11-arm` (`47561664331`) against the exact frozen ARM64 installer (`78e13e182aefab02039400ed84e9a528d9c87352cd6257849cc4923c8e817e9c` from `47558452897`) passed **22 / 22** UIA checks as well (with `edge_manual` pasting and verifying in Edge DOM while its internal UIA verification timed out before layout switch, and all 21 remaining checks passing with engine `ok`). Silent Inno Setup install/uninstall, `HKCU\...\Run` startup registration, and `--smoke-test` passed on both architectures.

## Root Causes Identified & Fixed

1. **Ad-hoc signing invalidating Accessibility TCC:** Previous builds used `codesign --sign -`, binding TCC to per-build `cdhash` requirements. Developer ID signing (`MACOS_SIGN_IDENTITY`) stabilizes the Designated Requirement via Team ID (`GDPAL5493N`).
2. **Browser `contenteditable` Non-Breaking Space (`U+00A0`):** Chrome/Chromium and Safari `contenteditable` editors emit `\u{00A0}` instead of `" "` (`U+0020`) at block end and normalize pasted trailing spaces back to `\u{00A0}`, breaking both trailing-space detection and replacement verification. Fixed in `AutoCorrection.isSpaceBoundary` and `AccessibilityBridge.normalizeSpaces`.
3. **Multi-paragraph `contenteditable` / ChatGPT ProseMirror boundary omission:** Chromium's `AXStringForRange` omits `\n` between `<p>` blocks, concatenating the previous paragraph's last word with the current word. Fixed via `AccessibilityBridge.paragraphTail` using public `AXTextMarker` APIs (`AXTextMarkerRangeCopyStartMarker`, `AXTextMarkerRangeCreate`, `AXParagraphTextMarkerRangeForTextMarker`, `AXStringForTextMarkerRange`).
4. **Incorrect Arabic Input Source ID:** `selectLayout` targeted `com.apple.keylayout.Arabic-PC` (with hyphen) instead of macOS's `com.apple.keylayout.ArabicPC`. Fixed in `InputSourceManager.swift` with dynamic language-matching fallback.
5. **Overly restrictive clipboard snapshot:** `snapshotClipboard(automaticOnly: true)` rejected clipboards carrying standard `public.html`/`public.rtf` formats. Replaced by `ClipboardManager` preserving materialized items up to 2 MB (auto) / 16 MB (manual) while still rejecting concealed/transient/promised items and checking `changeCount` for concurrent modifications.
6. **`AXUIElementCreateSystemWide()` `-25204` (`kAXErrorCannotComplete`) & silent AX write no-ops:** Switched primary focus lookup to `AXUIElementCreateApplication(pid)` with `SystemWide` fallback, enabled web-area `<input type="text">` while blocking Omnibox/Safari address bars, verified actual text mutation on both direct AX and paste paths, and switched boundary monitoring to `.keyDown` with invalidation on navigation/editing keys and focus changes.
7. **Conservative offline language detection:** Upgraded `AutoCorrection.swift` with `NSSpellChecker.shared` (`en` + `ar`) + completion frequency ranking, expanded Arabic-layout key coverage (`.;',./\`` and shifted Alef keys `H,Y,N,G,T,B`), and structural guards against URLs, emails, paths, CamelCase, `ALL_CAPS`, and tech/code tokens.

## Automated Unit & Regression Tests

- `23` converter tests passed (macOS `Converter.swift` + Windows `KeyboardConverter.cs`, `tests/cases.json`).
- `64` automatic detection tests passed (macOS `AutoCorrection.swift` + Windows `AutoCorrection.cs`, `tests/auto-cases.json`, covering bidirectional conversion, `\u{00A0}`, ProseMirror-style newlines, URLs, code identifiers, and protected tokens).
- `1006` known-word protection checks passed on both platforms (`shared/auto-words.json`).
- `3` isolated macOS `UserDefaults` onboarding & preference-preservation tests passed (`AppPreferences.swift`).
- `4` isolated Windows Registry preferences & startup registration tests passed (`SettingsStore.cs`).

## Observed Real-World GUI Validation

### macOS (`/Applications/Sammly KeySwitch.app`, Apple Silicon `arm64`)

- **TextEdit Rich Text:** Auto EN→AR (`hgsghl ` → `السلام `, switches to `ArabicPC`), Auto AR→EN (`اثممخ ` → `hello `, switches to `ABC`), Manual `Control + Option + L` (`hgsghl ugd;l` → `السلام عليكم`) — **PASS**.
- **TextEdit Plain Text:** Auto EN→AR (`hgsghl ` → `السلام `, `ugd;l ` → `عليكم `, `lpl] ` → `محمد `), Auto AR→EN (`اثممخ ` → `hello `, `اخص ` → `how `, `غخع ` → `you `), Manual (`w` → `ص`, `hgsghl ugd;l` → `السلام عليكم`), `Cmd+Z` Undo, Auto OFF toggle, Rapid Typing, valid-word/URL/code/Enter protections — **PASS (15/15)**.
- **Google Chrome:** `<input type="text">`, `<textarea>`, `<div contenteditable="true">`, and multi-paragraph ProseMirror (`pm-editor`) — Auto EN→AR, Auto AR→EN (`اثممخ`, `اخص`), Manual (`hgsghl ugd;l` → `السلام عليكم`), Enter NOT intercepted, `<input type="password">` protected, Omnibox URL bar protected — **PASS (16/16)**.
- **Live ChatGPT (`https://chatgpt.com` in Chrome, no submit):** Auto EN→AR (`hgsghl ` → `السلام `), Auto AR→EN (`اثممخ ` → `hello `, `اخص ` → `how `), Manual (`hgsghl ugd;l` → `السلام عليكم`) — **PASS (4/4)**.
- **Safari:** `<input type="text">`, `<textarea>`, `<div contenteditable="true">` — Auto EN→AR, Auto AR→EN (`اثممخ`), Manual (`hgsghl ugd;l` → `السلام عليكم`) — **PASS (9/9)**.
- **Stickies:** Native Cocoa text view Auto EN→AR (`hgsghl ` → `السلام `), Auto AR→EN (`اثممخ ` → `hello `) — **PASS (2/2)**.
- **Clipboard Preservation:** Plain-text (`SAVED_CLIPBOARD_TOKEN_987`) and rich HTML+text preserved intact across Chrome paste replacements — **PASS**.

### Windows (`win-x64` on `windows-2025` & `win-arm64` on `windows-11-arm` CI runners)

- **Installer, Tray/Hook, Startup, & Uninstaller:** Silent Inno Setup install, `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` registration, `--smoke-test` (`trayVisible=True hookActive=True`), and clean silent uninstallation removing binaries and Run key — **PASS on both x64 and ARM64**.
- **Notepad Interactive UIA:** Auto EN→AR (`hgsghl `, `ugd;l `, `lpl] `) + layout switch (`0x0401`), Auto AR→EN (`hello `, `how `, `you `) + layout switch (`0x0409`), rapid typing (`hgsghl ` at 5 ms), Auto OFF toggle check, and Manual `Ctrl + Alt + L` (`السلام عليكم`) — **11 / 11 PASS on x64 (`85ab90a`); 11 / 11 PASS on ARM64 (`604f428`)**.
- **Microsoft Edge & Google Chrome Interactive UIA:** `<input type="text">`, `<textarea>`, `<div contenteditable="true">`, Manual `Ctrl + Alt + L`, `<input type="password">` protection, and clipboard preservation (`SAVED_CLIPBOARD_WIN_987`) — **11 / 11 PASS on x64 (`85ab90a`, run `47558452897`) and 11 / 11 PASS on frozen ARM64 (`78e13e18...`, run `47561664331`)**.

## Release Readiness Decisions

- **macOS (`arm64` verified / Universal `arm64`+`x86_64` built):** **GO** (disclosing unnotarized Developer ID distribution and untested Intel hardware runtime).
- **Windows x64 (`win-x64`):** **GO** (`windows-2025` 22 / 22 interactive GUI + installer/uninstaller pass; disclosing unsigned package distribution).
- **Windows ARM64 (`win-arm64`):** **GO** (`windows-11-arm` 22 / 22 on exact frozen ARM64 installer `78e13e18...` in run `47561664331`; disclosing unsigned package distribution).

## Branding Verification

`bash scripts/fetch-branding.sh` and SHA-256 checksums across all 16 files under `assets/` verified unchanged byte-for-byte.
