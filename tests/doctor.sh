#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/home" DOTFILES_DIR="$sandbox/repo"
mkdir -p "$HOME/.config/fish" "$DOTFILES_DIR"
cp -R .stowrc hypr noctalia cava zsh "$DOTFILES_DIR/"
log="$sandbox/diagnosis"

expect_failure() {
  if ./setup.sh --doctor "$@" > "$log" 2>&1; then
    cat "$log" >&2
    exit 1
  fi
}

# A diagnosis must never fall through to an install, even with --with-deps.
expect_failure --desktop --with-deps
grep -q 'Checked 3 packages, 3 failures' "$log"
[[ ! -e "$HOME/.config/hypr" ]]
(cd "$DOTFILES_DIR" && stow --no-folding -t "$HOME" hypr noctalia cava && stow -t "$HOME" zsh)
./setup.sh --doctor > "$log"
grep -q 'Checked 4 packages, 0 failures' "$log"
./setup.sh --desktop --doctor > "$log"
grep -q 'Checked 3 packages, 0 failures' "$log"

link="$HOME/.config/noctalia/desktop.toml"
unlink "$link"
ln -s missing "$link"
printf 'if then\n' > "$DOTFILES_DIR/noctalia/.config/noctalia/screensaver.sh"
expect_failure --desktop
grep -q 'Expected .*desktop.toml' "$log"
grep -q 'Invalid syntax in .*screensaver.sh' "$log"
[[ $(readlink "$link") == missing ]]
echo "Doctor tests passed"
