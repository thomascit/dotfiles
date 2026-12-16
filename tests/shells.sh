#!/usr/bin/env bash
# Compare interactive helpers without opening a UI or changing real projects.
set -euo pipefail
cd "$(dirname "$0")/.."
sandbox=$(mktemp -d)
trap 'rm -rf "$sandbox"' EXIT
export HOME="$sandbox/test home" TMPDIR="$sandbox/temp files" PATH="$sandbox/bin:$PATH"
export TARGET="$HOME/project with spaces"
mkdir -p "$sandbox/bin" "$HOME/Projects" "$TARGET" "$TMPDIR"
cat > "$sandbox/bin/lazygit" <<'STUB'
#!/bin/sh
[ "$1" = "two words" ] || exit 2
printf '%s' "$TARGET" > "$LAZYGIT_NEW_DIR_FILE"
exit "${SIMULATE_EXIT:-0}"
STUB
printf '#!/bin/sh\nexit 1\n' > "$sandbox/bin/git"
printf '#!/bin/sh\nexit 130\n' > "$sandbox/bin/fzf"
chmod +x "$sandbox/bin/"*
export REPO="$PWD"
for shell in bash zsh fish; do
  case "$shell" in
    bash) args=(--norc); init='source "$REPO/zsh/.config/zsh/aliases.sh"' ;;
    zsh) args=(-f); init='source "$REPO/zsh/.config/zsh/aliases.sh"' ;;
    fish) args=(-N); init='source "$REPO/fish/.config/fish/aliases.fish"; source "$REPO/fish/.config/fish/functions.fish"' ;;
  esac
  run_shell() { "$shell" "${args[@]}" -c "$init; $1"; }
  pickers="bi bic bu buc pi pu yi yu pri pru ai au dnfi dnfu"
  if [[ $shell == fish ]]; then
    run_shell "functions -q $pickers"
  else
    run_shell "alias $pickers" >/dev/null
  fi
  run_shell 'lg "two words" && test "$PWD" = "$TARGET"'
  if SIMULATE_EXIT=17 run_shell 'lg "two words"'; then exit 1; else [[ $? == 17 ]]; fi
  [[ -z $(ls -A "$TMPDIR") ]]
  run_shell 'p' 2> "$sandbox/errors"
  [[ ! -s "$sandbox/errors" ]]
  if run_shell "pn test-$shell"; then exit 1; fi
  rmdir "$HOME/Projects/test-$shell"
  echo "$shell helper tests passed"
done
