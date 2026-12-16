#!/usr/bin/env bash
# Run with bash tests/wrappers.sh. All file operations use a disposable home.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/home" DOTFILES_DIR="$sandbox/repo"
mkdir "$HOME" "$DOTFILES_DIR"
cp .bashrc .zshrc .vimrc "$DOTFILES_DIR/"
source ./setup.sh

# A link may target personal content, a missing file, or an identical wrapper.
printf 'personal\n' > "$HOME/original"
ln -s original "$HOME/.bashrc"
ln -s missing "$HOME/.zshrc"
ln -s "$DOTFILES_DIR/.vimrc" "$HOME/.vimrc"
copy_wrapper_files
remove_wrapper_files
[[ $(cat "$HOME/original") == personal && ! -e "$HOME/missing" ]]
[[ $(readlink "$HOME/.bashrc") == original ]]
[[ $(readlink "$HOME/.zshrc") == missing ]]
[[ $(readlink "$HOME/.vimrc") == "$DOTFILES_DIR/.vimrc" ]]

# Repeat installation preserves the first backup. Uninstall needs a match.
unlink "$HOME/.bashrc"
unlink "$HOME/.zshrc"
unlink "$HOME/.vimrc"
cp "$HOME/original" "$HOME/.bashrc"
copy_wrapper_files
copy_wrapper_files
cmp "$HOME/.bashrc" "$DOTFILES_DIR/.bashrc"
cmp "$HOME/.bashrc.backup" "$HOME/original"
printf 'edited\n' > "$HOME/.zshrc"
unlink "$DOTFILES_DIR/.vimrc"
cp "$HOME/original" "$HOME/.vimrc"
remove_wrapper_files
cmp "$HOME/.bashrc" "$HOME/original"
[[ $(cat "$HOME/.zshrc") == edited ]]
cmp "$HOME/.vimrc" "$HOME/original"
echo "Wrapper tests passed"
