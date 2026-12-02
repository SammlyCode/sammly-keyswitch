# Release checklist

## Before publishing

- [ ] Test manual and automatic Space correction, focus/clipboard safety and keyboard switching on macOS 13+ using MANUAL-QA.md.
- [ ] Test conversion behavior on Windows 11 x64.
- [ ] Build macOS DMG.
- [ ] Build Windows installer.
- [ ] Verify app icon and preview images.
- [ ] Confirm README images render correctly on GitHub.
- [ ] Sign Windows release.
- [ ] Sign and notarize macOS release.
- [ ] Create GitHub release notes.
- [ ] Publish binaries to GitHub Releases.

## Included release assets

- Hero banner: `assets/previews/readme-hero.png`
- Social preview: `assets/previews/github-social-preview.png`
- macOS menu illustration: `assets/previews/macos-showcase.png`
- Windows menu illustration: `assets/previews/windows-showcase.png`
- App icon: `assets/icon-1024.png`

## Source publication and CI artifacts

Run `bash scripts/launch.sh` on a Mac to build locally only. Finish [manual QA](MANUAL-QA.md), then run `bash scripts/publish-github.sh` separately. On GitHub Actions, check both jobs and download their QA artifacts. Upload `assets/previews/github-social-preview.png` manually in the repository's Social preview settings. Keep QA artifacts separate from public releases. For a macOS production build configure `MACOS_SIGN_IDENTITY` (Developer ID Application) and `MACOS_NOTARY_PROFILE` (a local notarytool keychain profile), then run `bash scripts/build-macos.sh` in a clean build directory. For Windows, sign the final installer with your trusted code-signing setup and verify it. Never commit certificates, keys or tokens. Publish the signed binaries only after platform testing, with their SHA-256 hashes and release notes.
