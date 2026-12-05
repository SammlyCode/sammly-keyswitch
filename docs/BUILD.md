# Build guide

## Included assets

This repository already includes ready-made visual assets:

- `assets/icon-1024.png`
- `assets/previews/readme-hero.png`
- `assets/previews/github-social-preview.png`
- `assets/previews/macos-showcase.png`
- `assets/previews/windows-showcase.png`

You can use them directly in the GitHub repository, release notes, README, or marketing pages.

## macOS build

From the repository root:

```bash
# Ad-hoc local test build (note: TCC Accessibility resets on each rebuild because Designated Requirement is CDHash)
bash scripts/build-macos.sh

# Developer ID signed build (recommended: preserves TCC Accessibility across rebuilds via Team ID Designated Requirement)
MACOS_SIGN_IDENTITY="Developer ID Application: <Your Name> (<TEAM_ID>)" bash scripts/build-macos.sh

# Full notarized release build
MACOS_SIGN_IDENTITY="Developer ID Application: <Your Name> (<TEAM_ID>)" \
MACOS_NOTARY_PROFILE="<keychain-profile>" \
bash scripts/build-macos.sh
```

Expected output:

- `dist/Sammly-KeySwitch-1-macOS-Universal.dmg`
- `dist/Sammly-KeySwitch-1-macOS-Universal.dmg.sha256`

### Stable Accessibility Permission Strategy

- Ad-hoc builds (`codesign --sign -`) bind macOS TCC Accessibility to per-build `cdhash` values, so every rebuild invalidates the previous Accessibility permission.
- Signing with a persistent Developer ID Application certificate (`--options runtime --timestamp`) sets the Designated Requirement to `identifier "com.sammly.keyswitch"` + Team ID (`subject.OU`), allowing macOS to retain Accessibility authorization seamlessly across updates without modifying TCC or weakening system security.

## Windows build

Run on Windows PowerShell:

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\build-windows.ps1 -Runtime all
```

Expected outputs:

- `dist\Sammly-KeySwitch-1-Windows-x64-Setup.exe` & `.sha256`
- `dist\Sammly-KeySwitch-1-Windows-x64-Portable.zip` & `.sha256`
- `dist\Sammly-KeySwitch-1-Windows-arm64-Setup.exe` & `.sha256`
- `dist\Sammly-KeySwitch-1-Windows-arm64-Portable.zip` & `.sha256`

## Notes

- Public release builds should be signed.
- macOS public builds should also be notarized.
- Test the final installers on real target systems before publishing.

## Local QA build and separate source publication

From the extracted project on macOS, run `bash scripts/launch.sh`. It builds the universal QA DMG only and opens dist. Install from the DMG and finish the [manual QA checklist](MANUAL-QA.md) before separately running `bash scripts/publish-github.sh`. The publisher needs authorized GitHub CLI access. It does not publish unsigned binaries.

Both original publisher logos and production icons are already included; no branding download is needed. Public release installers require real-system testing; v1 packages are unnotarized on macOS (`GDPAL5493N` Developer ID signed) and unsigned on Windows (`win-x64` and `win-arm64`).

Auto Correct, keyboard layout switching, browser compatibility, and onboarding/startup consent are included on both macOS and Windows. Builds execute all shared converter, automatic detection, known-word, and isolated preference unit tests before packaging. See [MANUAL-QA.md](MANUAL-QA.md) and [VALIDATION.md](VALIDATION.md).
