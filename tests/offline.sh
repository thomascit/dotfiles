#!/usr/bin/env bash
# Exercise fresh and partially installed homes without contacting remotes.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox" ZDOTDIR="$sandbox" PATH="$sandbox/bin:$PATH"
export XDG_CONFIG_HOME="$HOME/.config" XDG_DATA_HOME="$HOME/.local/share" XDG_CACHE_HOME="$HOME/.cache"
mkdir -p "$HOME/bin" "$XDG_CONFIG_HOME"
cp -R zsh/.config/zsh vim/.config/vim "$XDG_CONFIG_HOME/"
cp .vimrc .zshrc "$HOME/"
cat > "$HOME/bin/git" <<'STUB'
#!/bin/sh
echo "$0 $*" >> "$HOME/downloads"
exit 1
STUB
chmod +x "$HOME/bin/git"
cp "$HOME/bin/git" "$HOME/bin/curl"
cp "$HOME/bin/git" "$HOME/bin/wget"
unset FAST_WORK_DIR

check_startup() {
  zsh -fc 'source "$HOME/.zshrc"; alias pi >/dev/null'
  vim -Nu "$HOME/.vimrc" -i NONE -es +'doautocmd VimEnter' +qa
  [[ ! -e "$HOME/downloads" && ! -e "$HOME/plug-install" ]]
}
check_startup

# A partial install must load the local plugin without requesting the others.
manager="$XDG_DATA_HOME/zinit/zinit.git"
mkdir -p "$manager" "$XDG_DATA_HOME/zinit/plugins/zsh-users---zsh-completions" "$HOME/.vim/autoload"
cat > "$manager/zinit.zsh" <<'STUB'
typeset -gA ZINIT
ZINIT[PLUGINS_DIR]="$HOME/.local/share/zinit/plugins"
zinit() { print -r -- "$2" >> "$HOME/requested"; }
STUB
cat > "$HOME/.vim/autoload/plug.vim" <<'STUB'
function! plug#begin()
  let g:plugs = {'vim-which-key': {'dir': expand('~/absent')}}
  command! -nargs=+ Plug echo ''
  command! -nargs=* PlugInstall call writefile(['unexpected'], expand('~/plug-install'))
endfunction
function! plug#end()
endfunction
STUB
check_startup
[[ $(cat "$HOME/requested") == zsh-users/zsh-completions ]]
# A cold cache uses the bundled theme, and a warm cache keeps custom content.
theme="$XDG_DATA_HOME/zinit/plugins/zdharma-continuum---fast-syntax-highlighting/share"
mkdir -p "$theme"
printf 'bundled\n' > "$theme/free_theme.zsh"
check_startup
cache="$XDG_CACHE_HOME/fsh/secondary_theme.zsh"
cmp "$theme/free_theme.zsh" "$cache"
printf 'custom\n' > "$cache"
check_startup
[[ $(cat "$cache") == custom ]]

: > "$HOME/requested"
export DOTFILES_DIR="$PWD"
source ./setup.sh
install_zinit
[[ $(wc -l < "$HOME/requested") -eq 5 ]]
echo "Offline startup tests passed"
