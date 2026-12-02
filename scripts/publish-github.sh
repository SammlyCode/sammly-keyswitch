#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
repo=SammlyCode/sammly-keyswitch
command -v gh >/dev/null || { echo 'Install GitHub CLI: brew install gh'; exit 1; }
gh auth status --hostname github.com >/dev/null 2>&1 || gh auth login --hostname github.com --git-protocol https --web
gh auth setup-git --hostname github.com
# Do not overwrite an unrelated existing repository, change visibility, or force push.
if gh repo view "$repo" >/dev/null 2>&1; then
  origin=$(git remote get-url origin 2>/dev/null || true)
  case "$origin" in
    "https://github.com/$repo"|"https://github.com/$repo.git"|"git@github.com:$repo.git") ;;
    *) echo "Repository already exists: https://github.com/$repo. Review it before pushing; no changes made." >&2; exit 1;;
  esac
else
  if [[ -d .git ]] && git remote get-url origin >/dev/null 2>&1; then echo 'Existing origin detected; refusing to replace it.' >&2; exit 1; fi
fi
if [[ ! -d .git ]]; then git init -b main; fi
[[ $(git symbolic-ref --short HEAD) == main ]] || { echo 'Expected main branch.' >&2; exit 1; }
git add .
if ! git diff --cached --quiet; then git commit -m 'feat: Sammly KeySwitch v1 community source'; fi
if ! gh repo view "$repo" >/dev/null 2>&1; then
  gh repo create "$repo" --public --source=. --remote=origin --push --description 'Free Arabic-English keyboard layout correction for macOS and Windows, by Sammly.' --homepage https://sammly.com/
else
  git push -u origin main
fi
# Optional metadata; repository contents have already been pushed if this fails.
gh repo edit "$repo" --add-topic keyboard-layout,arabic,macos,windows,accessibility,open-source || echo 'Set topics manually in GitHub.'
printf '\nSource: https://github.com/%s\nCI: https://github.com/%s/actions\n' "$repo" "$repo"
echo 'CI produces QA installers; no unsigned binary release is published automatically.'
