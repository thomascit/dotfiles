#!/usr/bin/env bash
# Exercise setup against a disposable checkout without network access.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/home" DOTFILES_DIR="$sandbox/repo"
mkdir -p "$HOME/.config/zsh" "$DOTFILES_DIR"
source ./setup.sh
read -r -a minimal <<< "$PACKAGES_MINIMAL"
cp -R .stowrc .bashrc .zshrc .vimrc "${minimal[@]}" "${PACKAGES_DESKTOP[@]}" "$DOTFILES_DIR/"
# Omit optional network downloads from this fixture.
unlink "$DOTFILES_DIR/ranger/.config/ranger/install-plugins.sh"

expect_failure() {
  if "$@" > "$sandbox/log" 2>&1; then
    echo "Unexpected success: $*" >&2
    exit 1
  fi
  grep -q "$expected" "$sandbox/log"
  if grep -q 'installation complete' "$sandbox/log"; then exit 1; fi
}

printf 'personal\n' > "$HOME/.bashrc"
printf 'conflict\n' > "$HOME/.config/zsh/zshrc"
expected='Stow failed' expect_failure ./setup.sh --minimal
[[ $(cat "$HOME/.bashrc") == personal && ! -e "$HOME/.config/bash" ]]
[[ $(cat "$HOME/.config/zsh/zshrc") == conflict ]]
unlink "$HOME/.config/zsh/zshrc"
mv "$DOTFILES_DIR/zsh" "$sandbox/zsh"
expected='Missing package directory' expect_failure ./setup.sh --minimal
[[ $(cat "$HOME/.bashrc") == personal && ! -e "$HOME/.config/bash" ]]
mv "$sandbox/zsh" "$DOTFILES_DIR/zsh"

state="$HOME/.local/state/noctalia/settings.toml"
mkdir -p "$(dirname "$state")"
printf 'config_version = 20\n' > "$state"
for pass in 1 2; do
  ./setup.sh --minimal > "$sandbox/log" 2>&1
  cmp "$HOME/.bashrc" .bashrc
  [[ ! -L "$HOME/RANGER.md" && ! -L "$HOME/TMUX.md" && ! -L "$HOME/ZSH.md" ]]
  [[ "$HOME/.config/bash/bashrc" -ef "$DOTFILES_DIR/bash/.config/bash/bashrc" ]]
  ./setup.sh --desktop >> "$sandbox/log" 2>&1
  [[ ! -L "$state" && $(cat "$state") == "config_version = 20" ]]
  [[ -L "$HOME/.config/hypr/hyprland.lua" && -L "$HOME/.config/noctalia/desktop.toml" ]]
done
unstow_packages "${PACKAGES_DESKTOP[*]}"
[[ ! -L "$HOME/.config/hypr/hyprland.lua" && ! -L "$HOME/.config/noctalia/desktop.toml" ]]
[[ ! -L "$state" && $(cat "$state") == "config_version = 20" ]]
echo "Stow tests passed"
