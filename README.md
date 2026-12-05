<p align="center"><a href="https://sammly.com"><img src="assets/brand/sammly-wordmark-original.webp" width="320" alt="Sammly Business Solutions | صمملي لحلول الأعمال التقنية"></a></p>
<p align="center"><a href="https://sammly.com"><img src="assets/icon-1024.png" width="100" alt="Sammly KeySwitch app icon"></a></p>

<h1 align="center">Sammly KeySwitch · 1</h1>
<p align="center"><strong>Fix Arabic ↔ English keyboard layout mistakes — automatically or with a shortcut</strong></p>
<p align="center">Free and open source · Offline · No accounts or subscriptions</p>
<p align="center"><a href="README.md">English</a> | <a href="README.ar.md">العربية</a> · <a href="https://github.com/SammlyCode/sammly-keyswitch/releases/tag/v1">Download v1</a> · <a href="https://sammly.com">Sammly | صمملي</a></p>

<p align="center"><img src="docs/visuals/keyswitch-overview.svg" width="100%" alt="Sammly KeySwitch: Arabic and English automatic keyboard layout correction"></p>

## What is KeySwitch?

Accidentally type Arabic while your keyboard is set to English, or the other way around? KeySwitch converts the physical keys to the intended layout. Common mistakes are corrected after **Space**. You can also select text and correct it with a shortcut. It is **not** a translation tool.

> **العربية:** تطبيق مجاني لتصحيح الكتابة الناتجة عن اختيار لغة الكيبورد الخطأ. [اقرأ الشرح العربي الكامل](README.ar.md).

## Download — version 1

| Platform | Installer | Portable | Checksums |
|---|---|---|---|
| macOS · Universal | [DMG](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg) | — | [SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-macOS-Universal.dmg.sha256) |
| Windows · x64 (Intel / AMD) | [Setup.exe](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe) | [ZIP](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip) | [SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Setup.exe.sha256) · [Portable SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-x64-Portable.zip.sha256) |
| Windows · ARM64 | [Setup.exe](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe) | [ZIP](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip) | [SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Setup.exe.sha256) · [Portable SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Windows-arm64-Portable.zip.sha256) |

[All release files](https://github.com/SammlyCode/sammly-keyswitch/releases/tag/v1) · [Source ZIP](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip) · [Source SHA-256](https://github.com/SammlyCode/sammly-keyswitch/releases/download/v1/Sammly-KeySwitch-1-Source.zip.sha256)

**Supported systems:** macOS 13+ (Universal Intel/Apple Silicon) and Windows 11 (x64/ARM64). Apple Silicon was tested live; Intel Mac hardware was not tested. Windows x64 and ARM64 were tested on hosted Windows environments. See the [validation report](docs/VALIDATION.md) for details and limitations.

## How to use

![How it works — type naturally, use Space or select text and press a shortcut](docs/visuals/keyswitch-how-it-works.svg)

| Mode | macOS | Windows |
|---|---|---|
| Automatic correction | Space | Space |
| Manual correction (select text first) | Control + Option + L | Ctrl + Alt + L |

| Typed on the wrong layout | Corrected text |
|---|---|
| `hgsghl` + Space | السلام |
| `ugd;l` + Space | عليكم |
| `lpl]` + Space | محمد |
| `اثممخ` + Space | hello |

Auto Correct is conservative: it corrects recognized mistakes, not every possible word. If a word is not detected, select it and use the shortcut. If the target keyboard is installed, the app can switch layouts after verifying a correction.

## Install and get started

![Quick start — download, install, approve macOS Accessibility, start typing](docs/visuals/keyswitch-quick-start.svg)

### macOS

1. Download the DMG and verify its SHA-256 checksum. Open it and drag **Sammly KeySwitch.app** into **Applications**.
2. Open the app from Applications. The app is Developer ID signed but **not notarized**. If macOS blocks this trusted download, use System Settings → Privacy & Security → **Open Anyway** only after verifying its origin and checksum. Never disable Gatekeeper.
3. Review the first-run options. Grant **Accessibility** in System Settings → Privacy & Security → Accessibility. The app activates once permission is detected.
4. Add **Arabic – PC** and **ABC/US English** in system keyboard settings. Use the menu-bar icon to control the app.

### Windows

1. Download the installer for your architecture (x64 is the usual choice for Intel/AMD PCs). Verify the SHA-256 checksum, then run Setup.exe. Or extract the Portable ZIP and open the app.
2. The Windows packages are **unsigned**. SmartScreen may warn about an unknown publisher. Only continue if you trust and verify the download; do not turn off Windows protections.
3. Review the first-run options and add **Arabic (101)** and **English (US)** in Windows language settings. Use the tray icon near the clock to control the app.

Startup is preselected during onboarding, with your consent. Core correction settings default to enabled on fresh installs. Existing preferences are preserved on updates.

## Why KeySwitch?

![Free, offline, Arabic and English, automatic and manual, macOS and Windows](docs/visuals/keyswitch-features.svg)

- Automatic correction after Space and manual correction of selected single-language text.
- Switch keyboard layouts after a verified correction, when both layouts are installed.
- Menu-bar/tray controls: Enabled, Auto Correct, Switch keyboard, Browser compatibility, startup and Quit.
- Local processing, no account, no subscription, no telemetry or persistent keystroke recording.
- Tested in TextEdit, Chrome, Safari and Stickies on macOS; Notepad, Edge and Chrome on Windows. Compatibility varies by editor.

## Privacy, permissions and limitations

Accessibility on macOS is required to read and replace text in supported editors; Windows uses native input and UI Automation. Browser compatibility may temporarily use the clipboard, with guarded restoration. Clipboard managers can observe temporary content, and restoration is not guaranteed. Disable Browser compatibility if you prefer not to use this path.

The app attempts to skip passwords, code, URLs, paths and unsupported fields, but detection and application compatibility are not perfect. Pause it before entering sensitive data or editing important unsaved content; review corrections and use Undo when needed. Automatic mode does not intercept Enter in chat applications. Supported layouts are US QWERTY and Arabic PC/101; mixed-script selections and ambiguous conversions may be declined.

**Pause or uninstall:** Turn off Auto Correct to keep manual mode, or turn off Enabled/Quit to stop correction. On macOS, turn off Launch at login, quit, remove the app from Applications and optionally remove its Accessibility entry. On Windows, quit and uninstall from Settings → Apps → Installed apps; portable users can disable startup, quit and remove the extracted folder.

## Open source and support

A free community service from [Sammly Business Solutions | صمملي لحلول الأعمال التقنية](https://sammly.com). Source code is under the [MIT license](LICENSE), excluding Sammly trademarks and branding assets.

[Arabic guide](README.ar.md) · [Build from source](docs/BUILD.md) · [Security & privacy](SECURITY.md) · [Validation](docs/VALIDATION.md) · [Release notes](docs/RELEASE-NOTES.md) · [Report an issue](https://github.com/SammlyCode/sammly-keyswitch/issues)

The visuals are explanatory illustrations, not screenshots. Please include your OS, keyboard layouts, editor and a harmless example when reporting a problem.
