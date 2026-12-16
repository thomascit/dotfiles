#!/usr/bin/env bash
# Exercise both clone paths using local Git repositories only.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export HOME="$sandbox" GIT_CONFIG_NOSYSTEM=1 GIT_ALLOW_PROTOCOL=file
export DOTFILES_BRANCH=feature/desktop
source ./setup.sh
repo="$sandbox/source"
git init -q -b main "$repo"
touch "$repo/.stowrc"
git -C "$repo" add .stowrc
git -C "$repo" -c user.name=Test -c user.email=test@example.invalid commit -qm initial
git -C "$repo" branch "$DOTFILES_BRANCH"
# Fail locally if the clone unexpectedly falls through to a download.
fetch_tarball() { error "Unexpected tarball fallback"; }
DOTFILES_REPO="$repo"
DOTFILES_REPO_HTTPS="$repo"
DOTFILES_DIR="$sandbox/first"
fetch_dotfiles
[[ $(git -C "$DOTFILES_DIR" branch --show-current) == "$DOTFILES_BRANCH" ]]

DOTFILES_REPO="$sandbox/missing"
DOTFILES_DIR="$sandbox/fallback"
fetch_dotfiles
[[ $(git -C "$DOTFILES_DIR" branch --show-current) == "$DOTFILES_BRANCH" ]]

DOTFILES_BRANCH=main
fetch_dotfiles
[[ $(git -C "$DOTFILES_DIR" branch --show-current) == feature/desktop ]]
DOTFILES_DIR="$sandbox/default"
fetch_dotfiles
[[ $(git -C "$DOTFILES_DIR" branch --show-current) == main ]]
echo "Branch tests passed"
