#!/usr/bin/env bash
# Exercise both Stow layouts and Ranger's XDG lookup without network access.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/home" PATH="$sandbox/bin:$PATH"
unset XDG_CONFIG_HOME
mkdir -p "$HOME/.config/ranger" "$sandbox/bin" "$sandbox/repo/ranger/.config/ranger"
cp .stowrc "$sandbox/repo/"
cp ranger/.config/ranger/{rc.conf,install-plugins.sh} "$sandbox/repo/ranger/.config/ranger/"
cat > "$sandbox/bin/git" <<'STUB'
#!/usr/bin/env bash
case "$1" in
  clone) mkdir -p "$4/.git" ;;
  -C) [[ $3 == checkout ]] && echo "$5" > "$2/revision" ;;
  *) exit 1 ;;
esac
STUB
chmod +x "$sandbox/bin/git"
ln -s git "$sandbox/bin/fzf"
ln -s git "$sandbox/bin/zoxide"

cd "$sandbox/repo"
installer=ranger/.config/ranger/install-plugins.sh
check_plugins() {
  bash "$installer"
  for plugin in ranger-devicons2 ranger-fzf-filter ranger-zoxide ranger-archives; do
    [[ -s "$1/ranger/plugins/$plugin/revision" ]]
  done
}

stow -t "$HOME" ranger
[[ -L "$HOME/.config/ranger/rc.conf" && ! -L "$HOME/.config/ranger" ]]
check_plugins "$HOME/.config"
[[ ! -e ranger/.config/ranger/plugins ]]

export XDG_CONFIG_HOME="$sandbox/custom config"
check_plugins "$XDG_CONFIG_HOME"
unset XDG_CONFIG_HOME
export HOME="$sandbox/other"
mkdir -p "$HOME/.config"
stow -t "$HOME" ranger
[[ -L "$HOME/.config/ranger" ]]
check_plugins "$HOME/.config"
[[ -d ranger/.config/ranger/plugins ]]
echo "Ranger plugin tests passed"
