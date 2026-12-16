#!/usr/bin/env bash
# Exercise the actual hook in a disposable repository, never the caller's index.
set -euo pipefail
cd "$(dirname "$0")/.."
command -v gitleaks >/dev/null || { echo "Install gitleaks to run this test" >&2; exit 1; }
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
export DOTFILES_DIR="$sandbox" GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
source ./setup.sh
git init -q "$sandbox"
cp -R .githooks "$sandbox/"
cd "$sandbox"
git config core.hooksPath custom
configure_git_hooks
[[ $(git config core.hooksPath) == custom ]]
git config --unset core.hooksPath
configure_git_hooks
[[ $(git config --local core.hooksPath) == .githooks ]]
printf 'clean\n' > sample.txt
git add sample.txt
# Synthetic, generated for this test only.
token="ghp_$(printf '%s' abc123 | git hash-object --stdin | cut -c1-36)"
printf 'token=%s\n' "$token" >> sample.txt
git hook run pre-commit
git add sample.txt
if git hook run pre-commit > scan.log 2>&1; then
  echo "Expected staged token to be blocked" >&2
  exit 1
fi
grep -qi 'leaks found' scan.log
if grep -Fq "$token" scan.log; then exit 1; fi
# Build a temporary baseline containing the test token to check removal.
baseline=$(git -c user.name=Test -c user.email=test@example.invalid commit-tree "$(git write-tree)" -m fixture)
git update-ref HEAD "$baseline"
printf 'clean\n' > sample.txt
git add sample.txt
git hook run pre-commit
echo "Gitleaks hook tests passed"
