# Security & Privacy Policy — Sammly KeySwitch v1

Report vulnerabilities via [sammly.com](https://sammly.com/) or private GitHub vulnerability reporting when enabled. Never submit actual credentials, customer text, tokens, or sensitive screenshots.

## Privacy Guarantees

- **100% offline execution:** Zero telemetry, zero analytics, zero cloud inference, zero user accounts, and zero background network requests. Website opening (`Visit sammly.com`) is strictly an explicit user action.
- **No keystroke logging or text persistence:** Typed characters and clipboard contents are never written to disk, logs, or diagnostics. Preferences store only boolean flags (`enabled`, `autoCorrectV1`, `switchLayout`, `browserPaste`, `onboardingDoneV1`, plus legacy migration flags) in macOS `UserDefaults` and `HKCU\Software\Sammly\KeySwitch` on Windows.

## Runtime Trust Boundary (macOS)

- **Manual mode (`Control + Option + L`):** Reads only the active editor's verified selected text range through macOS Accessibility (`AXUIElement`) after the user invokes the shortcut.
- **Automatic mode (opt-in after first-run consent):** Observes global `.keyDown` events strictly for `kVK_Space` (and invalidating navigation/editing key codes such as Return, Tab, Escape, Delete, Arrows) without reading `event.characters` or building a keystroke buffer. Mouse clicks and application switches invalidate pending boundary checks. Disabling Auto Correct, pausing Enabled, or quitting removes the event monitors.
- **Bounded inspection:** After Space, KeySwitch reads at most 64 UTF-16 code units before the caret via `AXStringForRange` / public `AXTextMarker` paragraph APIs (or bounded `AXValue` <= 16,384 UTF-16 units where `AXStringForRange` is unavailable). Offline detection uses `shared/auto-words.json`, structural code/URL/identifier filters, and macOS `NSSpellChecker` (`en` / `ar`).
- **Sensitive field & app exclusions:** Refuses processing whenever `IsSecureEventInputEnabled()` is true, on `AXSecureTextField` or password/secret-hinted controls, on browser address bars (Chrome Omnibox, Safari URL field), and on non-allowlisted apps such as terminals, code editors, and password managers in automatic mode. Still, accessibility providers can mislabel fields—disable Auto Correct before entering secrets or source code in unsupported contexts.
- **Guarded clipboard compatibility:** When direct `AXSelectedText` mutation is unsupported or ignored by a browser, Browser compatibility snapshots materialized clipboard items (up to 2 MiB in auto mode, 16 MiB in manual mode), skips concealed, transient, auto-generated, and promised pasteboard items (protecting password managers), verifies `changeCount`, pastes once, verifies text replacement, and restores the snapshot only if no concurrent write occurred. Disable Browser compatibility to disallow clipboard usage.

## Runtime Trust Boundary (Windows)

- **Automatic mode (`WH_KEYBOARD_LL`) & Manual mode (`Ctrl + Alt + L`):** Observes low-level keyboard events only for Space and navigation/editing invalidation keys (ignoring our own `OurExtraInfoTag` synthetic events) without recording typed characters.
- **Bounded inspection & exclusions:** Inspects at most 64 UTF-16 code units before the caret via Windows UI Automation (`TextPattern` with `ValuePattern` verification fallback on single-line inputs). Refuses password fields (`IsPasswordProperty`), sensitive hints, browser address bars, and blocked IDE/terminal/password-manager processes (`AutoCorrection` structural guards also protect code/URLs/paths/known words).
- **Guarded clipboard compatibility:** In browser controls (`msedge`, `chrome`, `brave`, `firefox`, `opera`, `vivaldi`, `arc`), Browser compatibility snapshots materialized clipboard formats (up to 2 MiB in auto mode, 16 MiB in manual mode), excludes protected clipboard formats (`ExcludeClipboardContentFromMonitorProcessing`, `ClipboardMonitorIgnore`, disabled history flags), verifies replacement via UIA, and restores the prior clipboard if sequence/content remains unchanged. Disable Browser compatibility in the tray menu to disallow clipboard usage.

## Build & Distribution Integrity

- Release macOS binaries are Universal (`arm64` + `x86_64`), Developer ID signed with Hardened Runtime and secure timestamps (`--options runtime --timestamp`), and currently distributed **unnotarized** (Apple Developer membership expired; verify SHA-256 and use System Settings → Privacy & Security → *Open Anyway*).
- Release Windows binaries (`win-x64` and `win-arm64`) are self-contained and currently distributed **unsigned** (no Authenticode certificate; verify SHA-256 before running).
- Branding integrity is verified against `assets/brand/SHA256SUMS` via `scripts/fetch-branding.sh`.
