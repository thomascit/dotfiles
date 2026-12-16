#!/usr/bin/env bash
# Exercise setup flows in a disposable home without contacting remotes.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/test home" DOTFILES_DIR="$sandbox/repo"
source ./setup.sh

# Reject unrelated directories without modifying their contents.
mkdir -p "$HOME" "$DOTFILES_DIR"
echo personal > "$DOTFILES_DIR/file"
if (fetch_dotfiles); then exit 1; fi
[[ $(cat "$DOTFILES_DIR/file") == personal ]]
mv "$DOTFILES_DIR" "$sandbox/source"

# A failed extraction must leave the destination available for a retry.
curl() { cp "$sandbox/archive" "$4"; }
echo invalid > "$sandbox/archive"
if fetch_tarball; then exit 1; fi
[[ ! -e "$DOTFILES_DIR" ]]
cp .stowrc "$sandbox/source/"
tar -czf "$sandbox/archive" -C "$sandbox" source
fetch_tarball
cmp .stowrc "$DOTFILES_DIR/.stowrc"

mkdir -p "$DOTFILES_DIR/reference/fonts/nested"
echo regular > "$DOTFILES_DIR/reference/fonts/test font.ttf"
echo bold > "$DOTFILES_DIR/reference/fonts/nested/bold.otf"
install_fonts
[[ $(cat "$HOME/Library/Fonts/test font.ttf") == regular ]]
[[ $(cat "$HOME/Library/Fonts/bold.otf") == bold ]]

cp -R .bashrc .vimrc .zshrc bash tmux vim "$DOTFILES_DIR/"
echo personal > "$HOME/.zshrc"
read_input() { read -r "$@"; }
run_custom_install <<< "tmux"
[[ -L "$HOME/.config/tmux" && ! -e "$HOME/.bashrc" ]]
run_custom_install <<< $'bash\tvim\ny'
cmp .bashrc "$HOME/.bashrc"
cmp .vimrc "$HOME/.vimrc"
[[ $(cat "$HOME/.zshrc") == personal && ! -e "$HOME/.zshrc.backup" ]]

mkdir -p "$HOME/.config/tmux/plugins/tpm"
PACKAGES_CLI="bash"
PACKAGES_TERMINALS="vim"
PACKAGES_DESKTOP=(tmux)
run_uninstall <<< $'1\ny'
[[ ! -L "$HOME/.config/tmux" && ! -e "$DOTFILES_DIR/tmux/.config/tmux/plugins/tpm" ]]
[[ ! -e "$HOME/.bashrc" && ! -e "$HOME/.vimrc" ]]
echo "Setup tests passed"
