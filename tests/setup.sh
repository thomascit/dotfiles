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

cp -R .bashrc .vimrc .zshrc bash vim "$DOTFILES_DIR/"
mkdir -p "$DOTFILES_DIR/tmux/.config/tmux"
cp tmux/.config/tmux/tmux.conf "$DOTFILES_DIR/tmux/.config/tmux/"
echo personal > "$HOME/.zshrc"
read_input() { read -r "$@"; }
run_custom_install <<< "tmux"
[[ -L "$HOME/.config/tmux" && ! -e "$HOME/.bashrc" ]]
run_custom_install <<< $'bash\tvim\ny'
cmp .bashrc "$HOME/.bashrc"
cmp .vimrc "$HOME/.vimrc"
[[ $(cat "$HOME/.zshrc") == personal && ! -e "$HOME/.zshrc.backup" ]]

# Simulate fresh installs without contacting upstream or loading shell plugins.
git() { [[ $1 == clone ]] && mkdir -p "$3/.git"; }
curl() { echo "${payload:-plugin}" > "$2"; return "${curl_status:-0}"; }
zsh() { :; }
install_tpm
install_zinit
# A partial response must leave the destination available for retry.
curl_status=18 payload=partial install_vim_plug
[[ ! -e "$HOME/.vim/autoload/plug.vim" ]]
[[ -z $(ls -A "$HOME/.vim/autoload") ]]
install_vim_plug
[[ $(cat "$HOME/.vim/autoload/plug.vim") == plugin ]]
mv "$HOME/.vim/autoload/plug.vim" "$sandbox/old.vim"
payload=updated install_vim_plug
[[ $(cat "$HOME/.local/state/dotfiles/plug.vim") == updated ]]
echo local > "$HOME/.config/tmux/plugins/tpm/changes"
echo unrelated > "$HOME/.local/share/zinit/keep"
PACKAGES_CLI="bash"
PACKAGES_TERMINALS="vim"
PACKAGES_DESKTOP=(tmux)
run_uninstall <<< $'1\ny'
[[ ! -L "$HOME/.config/tmux" && ! -e "$DOTFILES_DIR/tmux/.config/tmux/plugins/tpm" ]]
[[ ! -e "$HOME/.bashrc" && ! -e "$HOME/.vimrc" ]]
[[ ! -e "$HOME/.vim/autoload/plug.vim" && ! -e "$HOME/.local/share/zinit/zinit.git" ]]
[[ $(cat "$HOME/.local/share/zinit/keep") == unrelated ]]
[[ $(cat "$HOME"/.local/state/dotfiles/uninstall.*/tpm/changes) == local ]]

# Setup must never claim pre-existing managers or remove edited files.
mkdir -p "$HOME/.config/tmux/plugins/tpm" "$HOME/.local/share/zinit/zinit.git"
touch "$HOME/.local/share/zinit/zinit.git/zinit.zsh"
echo personal > "$HOME/.vim/autoload/plug.vim"
install_tpm
install_zinit
install_vim_plug
remove_plugin_managers
[[ $(cat "$HOME/.vim/autoload/plug.vim") == personal ]]
mv "$HOME/.vim/autoload/plug.vim" "$sandbox/personal.vim"
install_vim_plug
echo edited >> "$HOME/.vim/autoload/plug.vim"
remove_plugin_managers
[[ -d "$HOME/.config/tmux/plugins/tpm" && -f "$HOME/.local/share/zinit/zinit.git/zinit.zsh" ]]
grep -qx edited "$HOME/.vim/autoload/plug.vim"
echo "Setup tests passed"
