#!/usr/bin/env bash
# Test the full command with fake pacman and sudo. No package changes.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/home" DOTFILES_DIR="$sandbox/repo" PATH="$sandbox/bin:$PATH"
mkdir -p "$HOME" "$DOTFILES_DIR" "$sandbox/bin"
cp -R .stowrc hypr noctalia cava "$DOTFILES_DIR/"
cat > "$sandbox/bin/pacman" <<'STUB'
#!/usr/bin/env bash
echo "$*" >> "$HOME/transactions"
case "$1" in
  -Q) [[ $MODE == installed || ( $2 != stow && $2 != noctalia && $2 != thunar ) ]] ;;
  -Si) [[ $MODE != unavailable ]] ;;
  -S) [[ $MODE != failed && "$*" == "-S --needed stow noctalia thunar" ]] ;;
  *) exit 2 ;;
esac
STUB
cat > "$sandbox/bin/sudo" <<'STUB'
#!/usr/bin/env bash
[[ $1 == pacman ]] || exit 2
exec "$@"
STUB
chmod +x "$sandbox/bin/"*
link="$HOME/.config/hypr/hyprland.lua"
for mode in unavailable failed; do
  if MODE=$mode ./setup.sh --desktop --with-deps > "$sandbox/output" 2>&1; then
    echo "Unexpected success for $mode" >&2
    exit 1
  fi
  [[ ! -L $link ]]
  if [[ $mode == unavailable ]]; then
    if grep -q '^-S ' "$HOME/transactions"; then exit 1; fi
  else
    grep -q 'Desktop dependency installation failed' "$sandbox/output"
  fi
done
: > "$HOME/transactions"
MODE=missing ./setup.sh --with-deps --desktop > "$sandbox/output" 2>&1
grep -qx -- '-S --needed stow noctalia thunar' "$HOME/transactions"
[[ -L $link ]]
: > "$HOME/transactions"
MODE=installed ./setup.sh --desktop --with-deps > "$sandbox/output" 2>&1
for package in hyprland cmatrix cava thunar; do
  grep -qx -- "-Q $package" "$HOME/transactions"
done
[[ -L "$HOME/.config/cava/config" && -L "$HOME/.config/noctalia/screensaver.sh" ]]
if grep -q '^-S' "$HOME/transactions"; then exit 1; fi
: > "$HOME/transactions"
./setup.sh --desktop > "$sandbox/output" 2>&1
[[ ! -s $HOME/transactions ]]
echo "Desktop dependency tests passed"
