<p align="center">
  <img src="assets/previews/readme-hero.png" alt="Sammly KeySwitch hero banner">
</p>

<p align="center">
  <a href="https://sammly.com/"><img src="assets/icon-1024.png" width="110" alt="Sammly KeySwitch app icon"></a>
</p>
<h1 align="center">Sammly KeySwitch · 1</h1>
<p align="center"><strong>Wrong keyboard layout? Fix Arabic ↔ English mistakes automatically after Space or manually via shortcut.</strong></p>
<p align="center">صمملي لحلول الأعمال التقنية | A free open-source utility from <a href="https://sammly.com">Sammly Business Solutions · صمملي لحلول الأعمال التقنية</a></p>

## Download v1

Download the official **v1** packages from the [GitHub Release `v1`](https://github.com/SammlyCode/sammly-keyswitch/releases/tag/v1):

| Platform | Package | Direct Download | SHA-256 |
|---|---|---|---|
| **macOS** (Apple Silicon & Intel Universal, unnotarized) | macOS Universal `.dmg` | [`Sammly-KeySwitch-1-macOS-Universal.dmg`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg.sha256) |
| **Windows x64** (unsigned) | Installer `.exe` | [`Sammly-KeySwitch-1-Windows-x64-Setup.exe`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe.sha256) |
| **Windows x64** (unsigned) | Portable `.zip` | [`Sammly-KeySwitch-1-Windows-x64-Portable.zip`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip.sha256) |
| **Windows ARM64** (unsigned) | Installer `.exe` | [`Sammly-KeySwitch-1-Windows-arm64-Setup.exe`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe.sha256) |
| **Windows ARM64** (unsigned) | Portable `.zip` | [`Sammly-KeySwitch-1-Windows-arm64-Portable.zip`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip.sha256) |
| **Source Code** | Source Archive `.zip` | [`Sammly-KeySwitch-1-Source.zip`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip) | [`.sha256`](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip.sha256) |

> **Important signing & runtime disclosures:**
> - **macOS:** Signed with Developer ID (`GDPAL5493N`), Hardened Runtime, and secure timestamp, **not notarized by Apple** (membership expired). If Gatekeeper warns on first launch, verify the SHA-256 checksum, click **Done**, and open via **System Settings → Privacy & Security → Open Anyway**. Tested on Apple Silicon (`arm64`, macOS 27.0.1); Intel (`x86_64`) hardware runtime was not tested.
> - **Windows:** Installers and portable ZIPs are **not Authenticode-signed**. Windows SmartScreen may show an unknown-publisher prompt; verify the SHA-256 checksum before choosing **More info → Run anyway**. Validated on Windows Server 2025 (`windows-2025` x64, **22 / 22**) and Windows 11 ARM64 (`windows-11-arm`, **22 / 22**).

## Why KeySwitch?

The icon uses **w** and **ص**, which share a physical key on the supported layouts. Two opposing arrows represent correction in both directions. The original Sammly brand files are included unchanged; the illustrations and About panels use the supplied high-resolution mark.

Forgot to switch between Arabic and English before typing? KeySwitch maps the physical keys to the other keyboard layout. On both macOS and Windows, opt-in Auto Correct recognizes common words after Space, and manual selection (`Control + Option + L` / `Ctrl + Alt + L`) works across supported editors and browsers. This is keyboard-layout correction, not translation or general spelling correction.

| Typed with the wrong layout | Corrected text |
|---|---|
| `lpl]` | محمد |
| `hgsghl ugd;l` | السلام عليكم |
| `اثممخ` | hello |

## How it works

### Automatic correction (macOS & Windows)

1. **macOS:** Install **Sammly KeySwitch.app** into `/Applications/`, review the first-run onboarding (`Start at login` preselected with consent, all core toggles ON by default on fresh installs, existing preferences preserved on updates), and grant **Accessibility**—KeySwitch starts monitoring automatically without restarting.
   **Windows:** Run `Sammly-KeySwitch-1-Windows-x64-Setup.exe` (or `arm64-Setup.exe`) or the Portable ZIP, review first-run onboarding (`Start with Windows` preselected with consent), and ensure both **English (US)** and **Arabic (101)** keyboard layouts are added in Windows Language Settings.
2. Add **Arabic – PC** / **Arabic (101)** and **ABC / US English** input sources in OS keyboard settings. Leave **Switch keyboard · تبديل اللغة** enabled to switch layouts automatically after verified corrections.
3. In supported native editors (macOS: TextEdit plain/rich text, Stickies, Notes, Mail, Pages; Windows: Notepad) and browsers (macOS: Chrome, Safari, live ChatGPT; Windows: Microsoft Edge, Google Chrome — including `<input>`, `<textarea>`, and `contenteditable`), type `hgsghl` on English and press **Space**. It corrects to `السلام ` and switches to Arabic after verifying the replacement. Independently on Arabic, type `اثممخ` + Space to correct to `hello ` and switch to English.
4. Valid Arabic and English words, URLs, emails, file paths, code identifiers, password fields, browser address bars, and `Enter` keystrokes are protected. Offline detection combines curated vocabulary (`shared/auto-words.json`), protected tokens, and structural guards (plus macOS offline `NSSpellChecker` `en` / `ar` on macOS).
5. Disable Auto Correct before typing sensitive credentials or source code in non-code editors. See [manual QA](docs/MANUAL-QA.md) and [validation report](docs/VALIDATION.md).

### Manual correction (both platforms)

Select single-language text and press Control + Option + L (macOS) or Ctrl + Alt + L (Windows). Mixed-script selections are refused. The status will show a specific failure or paste result. The approved illustration below describes manual mode.

![Three-step usage guide](assets/previews/how-it-works.png)

## Preview

The approved illustrations describe manual-mode menu controls from the previous revision; they are not screenshots of a tested application. The new macOS menu also has Auto Correct and an automatic-mode status.

### macOS

![Illustrative macOS menu](assets/previews/macos-showcase.png)

### Windows

![Illustrative Windows tray menu](assets/previews/windows-showcase.png)

## Features

- Bidirectional Arabic 101 / Arabic–PC and US QWERTY mapping, with a common conversion table and shared test fixtures.
- Menu bar on macOS; system tray on Windows. Enable, pause, quit, visit Sammly, or configure optional launch at login.
- Optionally requests the target keyboard layout if it is already installed. No keyboard layouts are installed automatically.
- Direct accessibility replacement where supported; optional browser compatibility uses the clipboard briefly. No typed-text logging, no cloud, no telemetry, no accounts, no advertising requests, and no background updates. Auto mode observes global key-release events but examines only the Space key code; it never reads typed characters from those events.
- Opt-in Auto Correct on Space across macOS and Windows with an explicit pause/disable control, zero telemetry, zero keystroke persistence, and no administrator elevation or scheduled tasks.
- Refuses empty, oversized, mixed-script, secure, read-only, unsupported, or changed selections where the OS accessibility provider exposes the relevant properties.

## Supported systems and installation (after release)

**macOS 13 Ventura or later, Intel and Apple Silicon.** Download `Sammly-KeySwitch-1-macOS-Universal.dmg`, verify its SHA-256 checksum, drag **Sammly KeySwitch.app** into `/Applications/`, and open it from Applications. Because the macOS DMG is Developer ID–signed but not notarized, if macOS displays a Gatekeeper notice on first open: click **Done** (or **OK**), open **System Settings → Privacy & Security**, scroll to the Security section, and click **Open Anyway** next to *Sammly KeySwitch.app* after verifying the checksum. Do not disable Gatekeeper or grant Full Disk Access. On first launch, review the onboarding prompt (Enabled, Auto Correct, Switch keyboard, Browser compatibility, and Launch at login preselected ON with your consent) and grant **Accessibility** when prompted—KeySwitch activates automatically as soon as Accessibility is allowed.

**Windows 11 (x64 and ARM64).** Windows installers (`Sammly-KeySwitch-1-Windows-x64-Setup.exe` / `Sammly-KeySwitch-1-Windows-arm64-Setup.exe`) and portable builds (`Sammly-KeySwitch-1-Windows-x64-Portable.zip` / `Sammly-KeySwitch-1-Windows-arm64-Portable.zip`) are **unsigned**, so Windows SmartScreen may display an unknown-publisher prompt; verify the SHA-256 checksum, then choose **More info → Run anyway** if desired. Windows includes automatic Space correction, `Ctrl + Alt + L` manual correction, keyboard switching, browser compatibility, first-run onboarding (`Start with Windows` preselected ON with consent), and clean uninstall via *Settings → Apps → Installed apps*. Note: x64 was interactively verified on Windows Server 2025 (`windows-2025`) and ARM64 on Windows 11 (`windows-11-arm`).

Select the incorrectly typed text in an editable field. Press **Control + Option + L** on macOS or **Ctrl + Alt + L** on Windows. In the app menu, the status shows the result. Enable the Arabic–PC/Arabic 101 and US English input sources in your operating system if you want automatic switching. On first launch from Applications on macOS, Start at login is the default setup choice; choose it to register, or choose Not now. System approval may still be required. The Windows installer offers a preselected startup task. Both can be turned off.

### Compatibility & limitations

Manual mode requires an explicit, single-language selection. For automatic mode on macOS, only a word immediately before Space is considered in a supported editable field. The app prefers direct accessibility replacement in native editors. In supported browsers, the enabled-by-default Browser compatibility option uses verified selection and temporary clipboard Paste instead of relying on the selected-text setter. Automatic browser paste preserves empty clipboards or standard materialized clipboard items (plain text, HTML, RTF up to 2 MB) and skips concealed, transient, auto-generated, promised, or oversized clipboard items without overwriting concurrent copies. It skips protected, promised, oversized or changed clipboard content and never copies text from the editor. Clipboard managers may observe the temporary text; clipboard restoration and paste success cannot be guaranteed, so verify the result. Disable Browser compatibility to avoid clipboard access. Some browsers, Electron apps, terminals, Adobe editors, custom text controls or elevated apps may not expose the required selection/editability information; the app should decline in those cases. It is not guaranteed to work in every application. Windows initially supports single-line selections and uses Unicode input injection after checking the target and selection again. A focus race or partial input is still possible, so verify corrected text in important documents; use Undo in your editor if needed. macOS uses direct replacement or the browser compatibility path described above. Either platform can affect formatting or lose ambiguous punctuation/case; layout correction cannot always reconstruct the original keys exactly. Text containing both Arabic and Latin letters is intentionally declined. Avoid credentials, tokens, sensitive forms, and important unsaved work.

### Pause or remove

Use **Auto Correct** to turn automatic mode off while retaining the shortcut. Use **Enabled** to pause both modes on macOS (or the shortcut on Windows). **Quit** stops the process. On macOS, turn off Launch at login, quit, move the app to Trash, and remove its Accessibility entry if desired. On Windows, quit, then Settings → Apps → Installed apps → Sammly KeySwitch → Uninstall. The Windows installer removes its own startup entry and settings. On macOS, removing the app does not automatically remove its small preferences file.

## Build from source

See [BUILD.md](docs/BUILD.md). The repository already includes prepared visual assets for GitHub, documentation, and app branding.

- Hero banner: `assets/previews/readme-hero.png`
- Social preview: `assets/previews/github-social-preview.png`
- macOS showcase: `assets/previews/macos-showcase.png`
- Windows showcase: `assets/previews/windows-showcase.png`
- App icon source: `assets/icon-1024.png`

## GitHub publishing

A helper script is included:

```bash
bash scripts/publish-github.sh
```

The helper targets `SammlyCode/sammly-keyswitch`. Run `bash scripts/launch.sh` to build the local macOS DMG, and use [BUILD.md](docs/BUILD.md) for Windows builds. GitHub Actions builds and tests Windows `x64` and `ARM64` cleanly using standard free hosted runners.

## Security & privacy

See [SECURITY.md](SECURITY.md). Manual mode processes an explicitly selected string; automatic mode inspects a short suffix of a supported focused editor after Space, in memory. Neither mode logs keystrokes, sends telemetry, or contacts external servers. Opening `https://sammly.com` happens only when the user clicks it explicitly. Always verify release SHA-256 checksums before running unnotarized macOS or unsigned Windows binaries.

## A free service from Sammly Business Solutions

Sammly KeySwitch is a free, open-source service offered by [Sammly Business Solutions | صمملي لحلول الأعمال التقنية](https://sammly.com). Our goal is to make everyday Arabic and English typing effortless with a lightweight, privacy-conscious tool that runs 100% locally on your device. The source code is available under the MIT license; Sammly trademarks and branding assets under `assets/` are excluded from that license.

Bug reports and suggestions are welcome via GitHub Issues. Please report the operating-system version, keyboard layouts, target application, and a harmless example. [Arabic guide](README.ar.md) · [MIT license](LICENSE).

[Validation status](docs/VALIDATION.md) · [Release Notes](docs/RELEASE-NOTES.md) · [Quick start](START-HERE.txt)
