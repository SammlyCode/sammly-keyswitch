# Release checklist

## Before publishing

- [x] Test manual and automatic Space correction, focus/clipboard safety and keyboard switching on macOS (`arm64`; Intel runtime untested).
- [x] Test Auto Correct, Manual `Ctrl + Alt + L`, layout switching, Notepad/Edge/Chrome UIA, and clipboard preservation on Windows `x64` (`windows-2025`) and `ARM64` (`windows-11-arm`).
- [x] Build macOS DMG (`Developer ID` signed, unnotarized).
- [x] Build Windows installers and portable archives (`x64` & `ARM64`, unsigned).
- [x] Verify app icon and 16 branding assets via `scripts/fetch-branding.sh` (`SHA256SUMS`).
- [ ] Confirm README images render cleanly in public GitHub UI after explicit release approval.
- [ ] (Optional future commercial release) Sign Windows release with Authenticode certificate.
- [ ] (Optional future commercial release) Notarize macOS release once Apple Developer membership is renewed.
- [x] Prepare GitHub release notes (`docs/RELEASE-NOTES.md`).
- [ ] Publish repository/release publicly (WAIT for explicit user approval).

## Included release assets

- Hero banner: `assets/previews/readme-hero.png`
- Social preview: `assets/previews/github-social-preview.png`
- macOS menu illustration: `assets/previews/macos-showcase.png`
- Windows menu illustration: `assets/previews/windows-showcase.png`
- App icon: `assets/icon-1024.png`

## Source publication and CI artifacts

Run `bash scripts/launch.sh` on a Mac to build locally only. Finish [manual QA](MANUAL-QA.md), then run `bash scripts/publish-github.sh` separately. On GitHub Actions, check both jobs and download their QA artifacts. Upload `assets/previews/github-social-preview.png` manually in the repository's Social preview settings. Keep QA artifacts separate from public releases. For a macOS production build configure `MACOS_SIGN_IDENTITY` (Developer ID Application) and `MACOS_NOTARY_PROFILE` (a local notarytool keychain profile), then run `bash scripts/build-macos.sh` in a clean build directory. For Windows, sign the final installer with your trusted code-signing setup and verify it. Never commit certificates, keys or tokens. Publish the signed binaries only after platform testing, with their SHA-256 hashes and release notes.
