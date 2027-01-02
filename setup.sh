#!/usr/bin/env bash
#
# Dotfiles Setup Script
# Installs config files via GNU Stow
#

set -euo pipefail

# ─────────────────────────────────────────────────────────────────────────────
# Configuration
# ─────────────────────────────────────────────────────────────────────────────

DOTFILES_SLUG="thomascit/dotfiles"
DOTFILES_BRANCH="${DOTFILES_BRANCH:-main}"

# Three ways in, in order of preference:
#   SSH    — push access, needs a key on the host
#   HTTPS  — read-only clone, no key, still needs git
#   Tarball— no key and no git; leaves a plain directory with no .git
DOTFILES_REPO="git@github.com:${DOTFILES_SLUG}.git"
DOTFILES_REPO_HTTPS="https://github.com/${DOTFILES_SLUG}.git"
DOTFILES_TARBALL="https://codeload.github.com/${DOTFILES_SLUG}/tar.gz/refs/heads/${DOTFILES_BRANCH}"

# Detect dotfiles directory: use script location if run locally, otherwise default.
# BASH_SOURCE[0] is unset when the script is piped (curl … | bash), and under
# `set -u` that is fatal, so it must be expanded defensively.
if [[ -n "${BASH_SOURCE[0]:-}" ]]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
else
  SCRIPT_DIR=""
fi

# Precedence, most explicit first:
#   1. DOTFILES_DIR from the environment — the caller said exactly where
#   2. the script's own directory, when it sits in a checkout
#   3. the documented default (matches README and the `u` alias)
if [[ -n "${DOTFILES_DIR:-}" ]]; then
  :
elif [[ -n "$SCRIPT_DIR" && -f "$SCRIPT_DIR/.stowrc" ]]; then
  DOTFILES_DIR="$SCRIPT_DIR"
else
  DOTFILES_DIR="$HOME/Projects/dotfiles"
fi

# Keep the Linux desktop opt-in so --minimal stays safe on SSH hosts.
PACKAGES_DESKTOP=(hypr noctalia cava)
PACMAN_DEPS_DESKTOP=(
  git stow gitleaks hyprland noctalia xdg-desktop-portal-hyprland
  ghostty cmatrix cava python wireplumber firefox thunar xdg-utils ttf-jetbrains-mono-nerd
)
PACKAGES_CLI="atuin bash bat btop eza fish lazygit ranger starship superfile tmux vim zsh"
PACKAGES_TERMINALS="alacritty ghostty kitty"

# Headless/server subset: only tools that run entirely inside an SSH session.
# Shells, editor and multiplexer, plus config-only packages whose tools are in
# the Debian/Ubuntu repos. A stowed config for a tool you have not installed is
# just an unused symlink, so these cost nothing and activate later if you
# install the tool.
#
# Deliberately excluded:
#   atuin      — not in Debian 12; also expects a sync server
#   superfile  — not packaged in Debian/Ubuntu
#   terminals  — they run on the client machine, not the server
# zsh is required even if unused: bash/bashrc sources ~/.config/zsh/aliases.sh.
PACKAGES_MINIMAL="bash zsh fish tmux vim bat btop eza starship lazygit ranger"

# Packages install_apt_deps() will try. Availability is probed at runtime
# rather than assumed, so this list is safe across Debian and Ubuntu releases:
# whatever the host's repos do not carry is reported and skipped.
#   ncurses-term  provides the tmux-256color terminfo entry (tmux won't start
#                 without it, given tmux.conf's default-terminal)
#   curl          needed by install_vim_plug and the tarball fallback
# No clipboard tool (xclip/wl-clipboard): those need a display. Over SSH the
# shells and tmux copy via OSC 52, which the *client* terminal handles.
APT_DEPS_MINIMAL="git stow tmux vim fish zsh ncurses-term bat fd-find ripgrep \
fzf zoxide btop eza starship lazygit ranger trash-cli curl"

# Wrapper files to copy (not stowed) to $HOME
WRAPPER_FILES=".bashrc .zshrc .vimrc"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# ─────────────────────────────────────────────────────────────────────────────
# Helpers
# ─────────────────────────────────────────────────────────────────────────────

info()    { echo -e "${BLUE}[INFO]${NC} $1"; }
success() { echo -e "${GREEN}[OK]${NC} $1"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $1"; }
error()   { echo -e "${RED}[ERROR]${NC} $1"; exit 1; }
prompt()  { echo -e "${PURPLE}[?]${NC} $1"; }

read_input() { read -r "$@" </dev/tty; }

command_exists() { command -v "$1" &>/dev/null; }

detect_os() {
  case "$OSTYPE" in
  darwin*) OS="macos" ;;
  # Match any linux-*, not just linux-gnu: musl hosts (Alpine) are still Linux
  # and should not hard-error out of a config-only installer.
  linux*)  OS="linux" ;;
  *)       error "Unsupported OS: $OSTYPE" ;;
  esac

  # Distro name, for reporting only. Nothing branches on it: package manager
  # and tool availability are probed directly, so there is no distro or version
  # table here to fall out of date.
  DISTRO_NAME=""
  if [[ "$OS" == "linux" && -r /etc/os-release ]]; then
    DISTRO_NAME="$(. /etc/os-release 2>/dev/null && echo "${PRETTY_NAME:-}")"
  fi
}

# Is this a Debian-family host with apt available?
is_apt_host() {
  command_exists apt-get && command_exists apt-cache
}

# Resolve how to escalate for package installation. Sets SUDO to "" when already root, to "sudo"
# when available, or fails so callers can warn instead of exploding.
resolve_sudo() {
  SUDO=""
  if [[ ${EUID:-$(id -u)} -eq 0 ]]; then
    return 0
  fi
  if command_exists sudo; then
    SUDO="sudo"
    return 0
  fi
  return 1
}

# True when apt has a real installation candidate for the package. This is the
# core of "probe, don't assume": it answers whether *this* host can install the
# package, which is what actually matters, instead of hardcoding which release
# carries what.
apt_candidate() {
  local candidate
  candidate="$(apt-cache policy "$1" 2>/dev/null | awk '/Candidate:/ {print $2; exit}')"
  [[ -n "$candidate" && "$candidate" != "(none)" ]]
}

# Guard for macOS workstation flows.
require_macos() {
  if [[ "${OS:-}" != "macos" ]]; then
    error "This option is macOS-only. Use --desktop for Hyprland or --minimal for a server."
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Core Functions
# ─────────────────────────────────────────────────────────────────────────────

create_xdg_dirs() {
  info "Creating XDG directories..."
  mkdir -p "$HOME/.config"
  mkdir -p "$HOME/.local/bin"
  mkdir -p "$HOME/.local/share"
  mkdir -p "$HOME/.local/state"
  mkdir -p "$HOME/.local/state/vim/undo"
  mkdir -p "$HOME/.cache"
  success "XDG directories created"
}

# Download and unpack the repo as a tarball. This is the no-git, no-SSH-key
# path used when bootstrapping a bare host. The result is a plain directory
# with no .git, which is fine for stow (it only needs the files to stay put)
# but means updates have to be re-fetched rather than pulled.
fetch_tarball() (
  # Stage beside the destination so a failed extraction never becomes a checkout.
  local stage tmp_tar tmp_dir
  stage=$(mktemp -d "$(dirname "$DOTFILES_DIR")/.dotfiles.XXXXXX") || return 1
  trap 'rm -rf "$stage"' EXIT
  tmp_tar="$stage/archive.tar.gz"
  tmp_dir="$stage/tree"
  mkdir "$tmp_dir" || return 1

  info "Downloading $DOTFILES_TARBALL"
  if command_exists curl; then
    if ! curl -fsSL "$DOTFILES_TARBALL" -o "$tmp_tar"; then
      warn "Download failed"
      return 1
    fi
  elif command_exists wget; then
    if ! wget -qO "$tmp_tar" "$DOTFILES_TARBALL"; then
      warn "Download failed"
      return 1
    fi
  else
    warn "Neither curl nor wget is available"
    return 1
  fi

  if ! command_exists tar; then
    warn "tar is not available — cannot unpack"
    return 1
  fi

  # GitHub tarballs contain a single <repo>-<ref> top-level directory;
  # --strip-components=1 drops it from the staged tree.
  if ! tar -xzf "$tmp_tar" -C "$tmp_dir" --strip-components=1; then
    warn "Failed to unpack tarball"
    return 1
  fi

  # Sanity check: a valid checkout always has .stowrc at its root.
  if [[ ! -f "$tmp_dir/.stowrc" ]]; then
    warn "Unpacked tree does not look like the dotfiles repo (.stowrc missing)"
    return 1
  fi

  [[ ! -e "$DOTFILES_DIR" && ! -L "$DOTFILES_DIR" ]] || return 1
  mv "$tmp_dir" "$DOTFILES_DIR"
)

validate_checkout() {
  [[ -f "$DOTFILES_DIR/.stowrc" ]] ||
    error "Missing .stowrc in $DOTFILES_DIR. Check DOTFILES_DIR or move the incomplete checkout aside and retry."
}

fetch_dotfiles() {
  if [[ -e "$DOTFILES_DIR" || -L "$DOTFILES_DIR" ]]; then
    validate_checkout
    success "Dotfiles already at $DOTFILES_DIR"

    # A tarball checkout has no .git, so there is nothing to pull.
    if [[ ! -d "$DOTFILES_DIR/.git" ]]; then
      info "Not a git checkout (tarball install) — skipping update"
      return
    fi

    # Skip the rebase pull if the working tree is dirty — rebase would refuse
    # anyway, and we don't want to risk clobbering uncommitted local changes.
    if [[ -n "$(git -C "$DOTFILES_DIR" status --porcelain 2>/dev/null)" ]]; then
      warn "Working tree has uncommitted changes — skipping pull to protect local work"
      info "Commit or stash your changes, then run: git -C \"$DOTFILES_DIR\" pull --rebase"
    else
      info "Pulling latest changes..."
      git -C "$DOTFILES_DIR" pull --rebase || warn "Could not pull latest changes"
    fi
    return
  fi

  mkdir -p "$(dirname "$DOTFILES_DIR")"

  # Try in order of capability, so a host with a key keeps push access and a
  # bare host still gets a working checkout.
  if command_exists git; then
    info "Cloning via SSH..."
    # BatchMode stops ssh prompting for a passphrase or unknown host key, which
    # would hang an unattended bootstrap; ConnectTimeout bounds an unreachable
    # host. Deliberately not using StrictHostKeyChecking=accept-new: that would
    # make a first SSH clone succeed via silent trust-on-first-use, and the
    # HTTPS fallback below already covers that case safely.
    if GIT_SSH_COMMAND='ssh -o BatchMode=yes -o ConnectTimeout=5' \
       git clone --quiet --branch "$DOTFILES_BRANCH" "$DOTFILES_REPO" "$DOTFILES_DIR" 2>/dev/null; then
      success "Dotfiles cloned to $DOTFILES_DIR (SSH, push access)"
      return
    fi
    # Report which of the two likely causes it actually was, rather than guess.
    if compgen -G "$HOME/.ssh/id_*" >/dev/null 2>&1; then
      warn "SSH clone failed despite a key in ~/.ssh — is it registered with GitHub?"
    else
      warn "SSH clone failed (no SSH key on this host) — trying HTTPS"
    fi

    info "Cloning via HTTPS..."
    if git clone --quiet --branch "$DOTFILES_BRANCH" "$DOTFILES_REPO_HTTPS" "$DOTFILES_DIR"; then
      success "Dotfiles cloned to $DOTFILES_DIR (HTTPS, read-only)"
      info "For push access later: git -C \"$DOTFILES_DIR\" remote set-url origin $DOTFILES_REPO"
      return
    fi
    warn "HTTPS clone failed — trying tarball"
  else
    info "git not found — fetching a tarball instead"
  fi

  if fetch_tarball; then
    success "Dotfiles unpacked to $DOTFILES_DIR (tarball, no git history)"
    info "To convert to a git checkout later, install git and re-clone."
    return
  fi

  error "Could not obtain the dotfiles repo. Install git or curl/wget, or clone manually to $DOTFILES_DIR"
}

# Back-compat alias: older call sites and muscle memory use clone_dotfiles.
clone_dotfiles() { fetch_dotfiles; }

configure_git_hooks() {
  if [[ ! -d "$DOTFILES_DIR/.githooks" ]]; then
    return
  fi

  # Tarball installs have no .git, so `git config` would fail here — and under
  # set -e that would abort the whole run.
  if [[ ! -d "$DOTFILES_DIR/.git" ]]; then
    info "Not a git checkout — skipping git hooks setup"
    return
  fi

  local current_hooks
  current_hooks=$(git -C "$DOTFILES_DIR" config --get core.hooksPath || true)
  if [[ -n "$current_hooks" && "$current_hooks" != .githooks ]]; then
    warn "Keeping existing core.hooksPath=$current_hooks. Check pre-commit scanning manually."
    return
  fi
  info "Configuring git hooks (pre-commit secret scan)..."
  git -C "$DOTFILES_DIR" config core.hooksPath .githooks
  success "Git hooks enabled — pre-commit will run gitleaks on staged changes"

  if ! command_exists gitleaks; then
    warn "gitleaks is not installed — the pre-commit hook will skip scans until installed"
    if [[ "${OS:-}" == "macos" ]]; then
      info "Install with: brew install gitleaks"
    else
      info "Install: see https://github.com/gitleaks/gitleaks#installing"
    fi
  fi
}

run_stow() {
  local names="$1" package
  local -a packages
  shift
  command_exists stow || error "GNU Stow is required but not installed."
  read -r -a packages <<< "$names"
  [[ ${#packages[@]} -gt 0 ]] || error "No packages selected"
  for package in "${packages[@]}"; do
    [[ "$package" != -* && "$package" != .* && "$package" != */* ]] ||
      error "Invalid package name: $package"
    [[ -d "$DOTFILES_DIR/$package" ]] || error "Missing package directory: $package"
  done

  # Stow reads .stowrc from cwd. Plan the group in one invocation so a
  # conflict in a later package prevents linking the earlier packages too.
  info "Running stow $* for ${packages[*]}"
  (cd "$DOTFILES_DIR" && stow -v -t "$HOME" "$@" "${packages[@]}") ||
    error "Stow failed for ${packages[*]}. Resolve the errors above and retry."
}

stow_packages() {
  run_stow "$1" -R
}

unstow_packages() {
  run_stow "$1" -D
}

copy_wrapper_files() {
  info "Copying wrapper files to \$HOME..."

  for file in $WRAPPER_FILES; do
    if [[ -f "$DOTFILES_DIR/$file" ]]; then
      # The installer owns regular copies only. Test links before following them
      # with cmp or cp, including dangling links and links to directories.
      if [[ -L "$HOME/$file" ]]; then
        warn "$file is a symlink — leaving it and its target untouched"
        continue
      fi
      if [[ -e "$HOME/$file" && ! -f "$HOME/$file" ]]; then
        warn "$file is not a regular file — left in place"
        continue
      fi
      # Already our wrapper (e.g. a re-run): nothing to do. Without this check a
      # second run would "back up" the wrapper itself over the real original.
      if [[ -f "$HOME/$file" ]] && cmp -s "$DOTFILES_DIR/$file" "$HOME/$file"; then
        success "$file already up to date"
        continue
      fi
      if [[ -f "$HOME/$file" ]]; then
        if [[ -e "$HOME/$file.backup" || -L "$HOME/$file.backup" ]]; then
          # The first backup is the user's original; never overwrite it. The
          # current file differs from the wrapper (e.g. an installer appended
          # to it), so keep it too, under a timestamped name.
          local stamp
          stamp="$(date +%Y%m%d-%H%M%S)"
          if [[ -e "$HOME/$file.backup.$stamp" || -L "$HOME/$file.backup.$stamp" ]]; then
            warn "Backup $file.backup.$stamp already exists — leaving $file in place"
            continue
          fi
          info "Backing up modified $file to $file.backup.$stamp (original $file.backup kept)"
          mv "$HOME/$file" "$HOME/$file.backup.$stamp"
        else
          info "Backing up existing $file to $file.backup"
          mv "$HOME/$file" "$HOME/$file.backup"
        fi
      fi
      cp "$DOTFILES_DIR/$file" "$HOME/$file"
      success "Copied $file"
    fi
  done
}

remove_wrapper_files() {
  info "Removing wrapper files from \$HOME..."

  for file in $WRAPPER_FILES; do
    if [[ -L "$HOME/$file" ]]; then
      warn "$file is a symlink — left in place"
      continue
    fi
    if [[ -f "$HOME/$file" ]]; then
      # Only remove the file if it is our wrapper, never a user's own config.
      if [[ ! -f "$DOTFILES_DIR/$file" ]] || ! cmp -s "$DOTFILES_DIR/$file" "$HOME/$file"; then
        warn "Cannot verify $file against the dotfiles wrapper — left in place"
        continue
      fi
      rm "$HOME/$file"
      success "Removed $file"
      if [[ -f "$HOME/$file.backup" && ! -L "$HOME/$file.backup" ]]; then
        mv "$HOME/$file.backup" "$HOME/$file"
        info "Restored $file from backup"
      fi
    fi
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# Plugin Managers
# ─────────────────────────────────────────────────────────────────────────────

# Plugin managers and Ranger plugins are fetched over the network. Because the script
# runs under `set -e`, an unguarded failure here would abort the whole install
# partway through — after stowing, but before fonts and the closing prompts.
# Optional downloads warn and continue when a tool or network is unavailable.
install_tpm() {
  local tpm_dir="$HOME/.config/tmux/plugins/tpm"

  if [[ -d "$tpm_dir" ]]; then
    success "TPM already installed"
    return
  fi

  if [[ -e "$tpm_dir" || -L "$tpm_dir" ]]; then
    warn "Keeping existing $tpm_dir"
    return
  fi

  if ! command_exists git; then
    warn "git not found — skipping TPM install"
    return
  fi

  info "Installing TPM (Tmux Plugin Manager)..."
  if git clone https://github.com/tmux-plugins/tpm "$tpm_dir"; then
    touch "$tpm_dir/.git/dotfiles-installed"
    success "TPM installed"
    info "Run tmux and press <prefix>+I to install plugins"
  else
    warn "Could not clone TPM (no network?) — tmux will start without plugins"
  fi
}

install_vim_plug() (
  local plug_file="$HOME/.vim/autoload/plug.vim"

  if [[ -f "$plug_file" ]]; then
    success "vim-plug already installed"
    info "Run :PlugInstall in Vim to install missing plugins"
    return
  fi

  if [[ -e "$plug_file" || -L "$plug_file" ]]; then
    warn "Keeping existing $plug_file"
    return
  fi

  if ! command_exists curl; then
    warn "curl not found — skipping vim-plug install (vim works without it)"
    return
  fi

  info "Installing vim-plug..."
  local original="$HOME/.local/state/dotfiles/plug.vim"
  local download snapshot=""
  mkdir -p "$HOME/.vim/autoload"
  download=$(mktemp "$HOME/.vim/autoload/.plug.XXXXXXXX")
  trap 'rm -f "$download"; if [[ -n "$snapshot" ]]; then rm -f "$snapshot"; fi' EXIT
  if ! curl -fLo "$download" https://raw.githubusercontent.com/junegunn/vim-plug/master/plug.vim ||
      [[ ! -s "$download" ]]; then
    warn "Could not download vim-plug — retry with --plugins"
    return
  fi

  # Publish the complete download without overwriting a concurrent install.
  if ! ln "$download" "$plug_file"; then
    warn "Could not install $plug_file — leaving the existing path untouched"
    return
  fi

  # Keep a separate copy so edits to the live file remain detectable.
  if [[ -L "$original" || ( -e "$original" && ! -f "$original" ) ]]; then
    warn "Keeping unexpected path at $original"
  else
    mkdir -p "$HOME/.local/state/dotfiles"
    snapshot=$(mktemp "$HOME/.local/state/dotfiles/.plug.XXXXXXXX")
    cp "$download" "$snapshot"
    mv -f "$snapshot" "$original"
  fi
  success "vim-plug installed"
  info "Run vim and execute :PlugInstall to install plugins"
)

install_ranger_plugins() {
  local installer="$DOTFILES_DIR/ranger/.config/ranger/install-plugins.sh"
  if [[ -f "$installer" ]]; then
    if ! bash "$installer"; then
      warn "Ranger plugin install failed — continuing"
    fi
  else
    warn "Ranger plugin installer not found — skipping"
  fi
}

install_zinit() {
  local zinit_dir="$HOME/.local/share/zinit/zinit.git"

  if [[ ! -f "$zinit_dir/zinit.zsh" ]]; then
    if [[ -e "$zinit_dir" || -L "$zinit_dir" ]]; then
      warn "Keeping existing $zinit_dir"
      return
    fi
    if ! command_exists git; then
      warn "git not found — skipping Zinit install"
      return
    fi
    info "Installing Zinit (Zsh plugin manager)..."
    mkdir -p "$(dirname "$zinit_dir")"
    if ! git clone https://github.com/zdharma-continuum/zinit "$zinit_dir"; then
      warn "Could not clone Zinit — zsh will start without plugins"
      return
    fi
    touch "$zinit_dir/.git/dotfiles-installed"
  fi

  if ! command_exists zsh; then
    warn "Install zsh and rerun --plugins to install Zinit plugins"
    return
  fi
  info "Loading Zinit and installing missing Zsh plugins..."
  if ! zsh -fic 'source "$1" install' setup "$DOTFILES_DIR/zsh/.config/zsh/plugins.zsh"; then
    warn "Some Zsh plugins failed to install — retry with --plugins"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Dependencies from configured package repositories
# ─────────────────────────────────────────────────────────────────────────────

install_desktop_deps() {
  command_exists pacman || error "--desktop --with-deps requires pacman. Use --desktop for configs only."
  local pkg
  local -a missing=()
  for pkg in "${PACMAN_DEPS_DESKTOP[@]}"; do
    if ! pacman -Q "$pkg" >/dev/null 2>&1; then
      missing+=("$pkg")
    fi
  done
  if [[ ${#missing[@]} -eq 0 ]]; then
    success "Desktop dependencies already installed"
    return
  fi

  # Check configured repositories before asking for privileges. Never refresh
  # the package database separately from a full system upgrade.
  pacman -Si "${missing[@]}" >/dev/null ||
    error "Missing repository packages. Check pacman output or install dependencies manually and run --desktop."
  resolve_sudo || error "Installing ${missing[*]} requires sudo or root."
  info "Installing desktop dependencies: ${missing[*]}"
  # Keep pacman's confirmation prompt separate from a piped setup script.
  if [[ -z "$SCRIPT_DIR" ]]; then
    $SUDO pacman -S --needed "${missing[@]}" </dev/tty || error "Desktop dependency installation failed"
  else
    $SUDO pacman -S --needed "${missing[@]}" || error "Desktop dependency installation failed"
  fi
}

install_apt_deps() {
  if ! is_apt_host; then
    warn "Not a Debian/Ubuntu host (no apt) — skipping dependency install"
    return
  fi

  if ! resolve_sudo; then
    warn "Not root and sudo not available — skipping dependency install"
    info "Install manually: $APT_DEPS_MINIMAL"
    return
  fi

  info "Refreshing apt package lists..."
  if ! $SUDO apt-get update -qq; then
    warn "apt-get update failed — continuing with existing package lists"
  fi

  # Split the wanted list by what this host can actually see. A package missing
  # here means the distro release does not carry it, which is expected on older
  # releases (Debian 12 has no eza, starship, lazygit or atuin, for example).
  local available=() missing=() pkg
  for pkg in $APT_DEPS_MINIMAL; do
    if apt_candidate "$pkg"; then
      available+=("$pkg")
    else
      missing+=("$pkg")
    fi
  done

  if ((${#available[@]})); then
    info "Installing ${#available[@]} package(s): ${available[*]}"
    if $SUDO apt-get install -y -qq "${available[@]}"; then
      success "Dependencies installed"
    else
      warn "Some packages failed to install — see apt output above"
    fi
  else
    warn "No candidate packages found — are your apt sources configured?"
  fi

  if ((${#missing[@]})); then
    echo ""
    warn "Not available in this host's repos: ${missing[*]}"
    info "The stowed configs guard for these, so their absence is handled."
    info "To get them, use a newer release or install them by another route."
  fi
}

# Debian/Ubuntu ship fd as `fdfind`, because the `fd` name is taken by another
# package. The shell configs alias `fd=fdfind`, but an alias only exists in an
# interactive shell — so plain scripts, tmux's run-shell/popups and function
# bodies all still call a `fd` that does not exist. A real binary on PATH fixes
# every one of those at once, which is also what Debian's own fd-find docs
# suggest doing.
ensure_fd_shim() {
  command_exists fdfind || return 0   # nothing to shim (macOS, or fd absent)
  command_exists fd && return 0       # a real fd is already on PATH

  local shim="$HOME/.local/bin/fd"
  if [[ -e "$shim" || -L "$shim" ]]; then
    return 0
  fi

  mkdir -p "$HOME/.local/bin"
  if ln -s "$(command -v fdfind)" "$shim"; then
    success "Linked fd -> fdfind at $shim"
    # Make it visible for the rest of this run (e.g. report_capabilities), the
    # same way the shell configs put ~/.local/bin on PATH.
    case ":$PATH:" in
      *":$HOME/.local/bin:"*) ;;
      *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac
  else
    warn "Could not create fd shim at $shim — tmux pickers using fd may fail"
  fi
}

install_atuin() {
  if command_exists atuin; then
    success "Atuin already installed"
    return
  fi

  info "Installing Atuin..."
  if [[ "${OS:-}" == "macos" ]] && command_exists brew; then
    # Guarded like the other network steps: a failure must not abort the run.
    if brew install atuin; then
      success "Atuin installed"
    else
      warn "Could not install atuin via Homebrew — continuing"
    fi
  else
    warn "Please install atuin manually: https://atuin.sh/docs/install"
  fi
}

# Keep the entire clone, including local commits, stashes and ignored files.
archive_plugin_manager() {
  local dir="$1" backup
  [[ -e "$dir" || -L "$dir" ]] || return 0
  if [[ -L "$dir" || -L "$dir/.git" || ! -f "$dir/.git/dotfiles-installed" ]]; then
    warn "Keeping unmarked or linked manager at $dir"
    return
  fi
  mkdir -p "$HOME/.local/state/dotfiles"
  backup=$(mktemp -d "$HOME/.local/state/dotfiles/uninstall.XXXXXXXX")
  mv "$dir" "$backup/"
  success "Moved $dir to $backup/"
}

remove_plugin_managers() {
  local plug_file="$HOME/.vim/autoload/plug.vim"
  local original="$HOME/.local/state/dotfiles/plug.vim"
  archive_plugin_manager "$HOME/.config/tmux/plugins/tpm"
  archive_plugin_manager "$HOME/.local/share/zinit/zinit.git"

  if [[ -f "$plug_file" && ! -L "$plug_file" && -f "$original" && ! -L "$original" ]] &&
      cmp -s "$plug_file" "$original"; then
    rm "$plug_file" "$original"
    success "Removed vim-plug"
  elif [[ -e "$plug_file" || -L "$plug_file" ]]; then
    warn "Keeping modified or unmanaged $plug_file"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Fonts (from local reference directory only)
# ─────────────────────────────────────────────────────────────────────────────

install_fonts() {
  local fonts_dir="$DOTFILES_DIR/reference/fonts"

  if [[ ! -d "$fonts_dir" ]]; then
    warn "No fonts directory found at $fonts_dir, skipping"
    return
  fi

  info "Installing fonts from $fonts_dir..."

  # macOS only: over SSH, glyphs are rendered by the client terminal, so a
  # server never needs fonts.
  local dest="$HOME/Library/Fonts"

  mkdir -p "$dest"
  find "$fonts_dir" -type f \( -name "*.ttf" -o -name "*.otf" \) -exec sh -c '
    dest=$1
    shift
    cp "$@" "$dest/"
  ' sh "$dest" {} +

  success "Fonts installed to $dest"
}

# ─────────────────────────────────────────────────────────────────────────────
# Install Flows
# ─────────────────────────────────────────────────────────────────────────────

# Report which optional tools are present, so it is obvious what will and will
# not work after a minimal install. The configs guard for all of these, so an
# absent tool is a missing feature rather than a broken shell.
report_capabilities() {
  echo ""
  echo -e "${CYAN}Tool availability:${NC}"

  local tool
  for tool in zsh fish tmux vim starship zoxide fzf rg fd fdfind bat batcat eza btop lazygit trash; do
    if command_exists "$tool"; then
      printf "  ${GREEN}%-14s present${NC}\n" "$tool"
    else
      printf "  ${YELLOW}%-14s absent${NC}\n" "$tool"
    fi
  done

  # tmux refuses to start without this terminfo entry, so call it out directly.
  if command_exists infocmp && infocmp tmux-256color >/dev/null 2>&1; then
    printf "  ${GREEN}%-14s present${NC}\n" "tmux-256color"
  else
    printf "  ${YELLOW}%-14s absent  (tmux falls back to screen-256color)${NC}\n" "tmux-256color"
  fi
}

# Headless install: configs and Ranger plugins, no prompts. Safe to run
# unattended over SSH, which the interactive flows are not — read_input() reads
# from /dev/tty, so anything with a prompt cannot be scripted.
run_minimal_install() {
  info "Installing minimal (server) config set..."
  [[ -n "${DISTRO_NAME:-}" ]] && info "Distro: $DISTRO_NAME"

  create_xdg_dirs

  # Dependencies first: this may be the step that installs git and stow, both of
  # which the fetch and stow below need. That ordering is what lets
  # `curl … | bash -s -- --minimal --with-deps` work on a completely bare host.
  if [[ "${WITH_DEPS:-0}" == "1" ]]; then
    install_apt_deps
    ensure_prereqs
  else
    info "Skipping dependency install (pass --with-deps to install via apt)"
  fi

  fetch_dotfiles
  ensure_fd_shim
  stow_packages "$PACKAGES_MINIMAL"
  copy_wrapper_files
  install_ranger_plugins

  # No git hooks here: the pre-commit secret scan only matters where commits
  # happen, and a server checkout is read-only in practice. Running it would
  # just emit a gitleaks-not-installed warning that cannot be acted on.
  info "Skipping git hooks (server install, no commits expected)"
  info "If you later enable push access: git -C \"$DOTFILES_DIR\" config core.hooksPath .githooks"

  # Deliberately skipped for a server: fonts (glyphs come from the client
  # terminal, not the host), and TPM/vim-plug/Zinit (all require network).
  report_capabilities

  echo ""
  success "Minimal installation complete!"
  info "Skipped: fonts and TPM/vim-plug/Zinit. Ranger plugin downloads were attempted."
  # $0 is "bash" when piped, so point at the on-disk copy instead.
  info "To add plugin managers later on a networked host: $DOTFILES_DIR/setup.sh --plugins"
  info "Clipboard over SSH uses OSC 52: \`c\` and tmux copy-mode reach your local clipboard"
  info "when the client terminal allows it (Ghostty and kitty do by default)."
}

run_full_install() {
  info "Installing all configs..."

  create_xdg_dirs
  clone_dotfiles
  configure_git_hooks

  stow_packages "$PACKAGES_CLI"
  copy_wrapper_files
  install_atuin
  install_tpm
  install_vim_plug
  install_zinit
  install_ranger_plugins
  install_fonts

  echo ""
  prompt "Install terminal emulator configs? (y/n)"
  read_input ans_term
  [[ "$ans_term" =~ ^[Yy]$ ]] && stow_packages "$PACKAGES_TERMINALS"

  success "Full installation complete!"
}

run_custom_install() {
  create_xdg_dirs
  clone_dotfiles
  configure_git_hooks

  echo ""
  echo -e "${CYAN}Available packages:${NC}"
  echo ""
  echo -e "  ${YELLOW}CLI:${NC}       $PACKAGES_CLI"
  echo -e "  ${YELLOW}Minimal:${NC}   $PACKAGES_MINIMAL"
  echo -e "  ${YELLOW}Terminals:${NC} $PACKAGES_TERMINALS"
  echo ""
  prompt "Enter packages to stow (space-separated):"
  read_input SELECTED_PACKAGES

  if [[ -z "$SELECTED_PACKAGES" ]]; then
    warn "No packages selected"
    return
  fi

  stow_packages "$SELECTED_PACKAGES"

  local WRAPPER_FILES="" package
  local -a selected
  read -r -a selected <<< "$SELECTED_PACKAGES"
  for package in "${selected[@]}"; do
    case "$package" in
      bash|zsh|vim) WRAPPER_FILES="${WRAPPER_FILES:+$WRAPPER_FILES }.${package}rc" ;;
    esac
  done
  if [[ -n "$WRAPPER_FILES" ]]; then
    echo ""
    prompt "Copy $WRAPPER_FILES to \$HOME? (y/n)"
    read_input ans_wrap
    [[ "$ans_wrap" =~ ^[Yy]$ ]] && copy_wrapper_files
  fi

  success "Custom installation complete!"
}

run_plugin_managers_only() {
  info "Installing plugin managers..."
  create_xdg_dirs
  install_atuin
  install_tpm
  install_vim_plug
  install_zinit
  install_ranger_plugins
  success "Plugin managers installed!"
}

run_fonts_only() {
  clone_dotfiles
  install_fonts
}

run_desktop_install() {
  [[ "$OS" == linux ]] || error "--desktop requires Linux"
  if [[ "${WITH_DEPS:-0}" == 1 ]]; then
    install_desktop_deps
  fi
  ensure_prereqs
  if [[ -d "$DOTFILES_DIR" ]]; then
    validate_checkout
  else
    fetch_dotfiles
  fi
  # Keep real directories for Noctalia caches and other machine-local state.
  run_stow "${PACKAGES_DESKTOP[*]}" --no-folding
  configure_git_hooks
  success "Linked Hyprland, Noctalia and CAVA configs"
}

run_uninstall() {
  echo ""
  echo -e "${CYAN}Uninstall Options:${NC}"
  echo "  1) Full uninstall (unstow all + remove plugins + remove wrappers)"
  echo "  2) Unstow packages only"
  echo "  3) Remove plugin managers only"
  echo "  4) Remove wrapper files only"
  echo "  5) Cancel"
  echo ""
  prompt "Select option [1-5]:"
  read_input uninstall_choice

  case "$uninstall_choice" in
  1)
    prompt "This will unstow packages, remove matching wrappers and archive managed clones and remove matching vim-plug. Continue? (y/n)"
    read_input confirm
    if [[ "$confirm" =~ ^[Yy]$ ]]; then
      # TPM may live inside a folded tmux link that unstow removes.
      remove_plugin_managers
      unstow_packages "$PACKAGES_CLI $PACKAGES_TERMINALS ${PACKAGES_DESKTOP[*]}"
      remove_wrapper_files
      success "Full uninstall complete!"
    else
      info "Cancelled"
    fi
    ;;
  2)
    echo ""
    echo -e "${CYAN}Unstow Options:${NC}"
    echo "  1) All packages"
    echo "  2) CLI packages"
    echo "  3) Minimal (server) packages"
    echo "  4) Terminal emulators"
    echo "  5) Custom"
    echo "  6) Linux desktop"
    echo ""
    prompt "Select packages to unstow [1-6]:"
    read_input unstow_choice

    case "$unstow_choice" in
    1) unstow_packages "$PACKAGES_CLI $PACKAGES_TERMINALS ${PACKAGES_DESKTOP[*]}" ;;
    2) unstow_packages "$PACKAGES_CLI" ;;
    3) unstow_packages "$PACKAGES_MINIMAL" ;;
    4) unstow_packages "$PACKAGES_TERMINALS" ;;
    6) unstow_packages "${PACKAGES_DESKTOP[*]}" ;;
    5)
      prompt "Enter packages to unstow (space-separated):"
      read_input SELECTED_PACKAGES
      unstow_packages "$SELECTED_PACKAGES"
      ;;
    *) warn "Invalid option" ;;
    esac
    ;;
  3) remove_plugin_managers ;;
  4) remove_wrapper_files ;;
  5) info "Cancelled" ;;
  *) warn "Invalid option" ;;
  esac
}

# ─────────────────────────────────────────────────────────────────────────────
# Banner & Menu
# ─────────────────────────────────────────────────────────────────────────────

show_banner() {
  echo -e "${PURPLE}"
  cat <<'EOF'
 ██████╗  ██████╗ ████████╗███████╗██╗██╗     ███████╗███████╗
 ██╔══██╗██╔═══██╗╚══██╔══╝██╔════╝██║██║     ██╔════╝██╔════╝
 ██║  ██║██║   ██║   ██║   █████╗  ██║██║     █████╗  ███████╗
 ██║  ██║██║   ██║   ██║   ██╔══╝  ██║██║     ██╔══╝  ╚════██║
 ██████╔╝╚██████╔╝   ██║   ██║     ██║███████╗███████╗███████║
 ╚═════╝  ╚═════╝    ╚═╝   ╚═╝     ╚═╝╚══════╝╚══════╝╚══════╝
EOF
  echo -e "${NC}"
  echo -e "${CYAN}Dotfiles Config Installer${NC}"
  echo ""
}

show_menu() {
  echo ""
  echo -e "${CYAN}Options:${NC}"
  if [[ "$OS" == "macos" ]]; then
    echo "  1) Full install (CLI + wrappers + plugin managers + fonts)"
    echo "  2) Custom install (select packages)"
    echo "  3) Install plugin managers and Ranger plugins (TPM, vim-plug, Zinit)"
    echo "  4) Install fonts only"
    echo "  5) Uninstall"
    echo "  6) Exit"
  else
    echo "  1) Server install (headless configs + Ranger plugins)"
    echo "  2) Server install + apt dependencies (needs root or sudo)"
    echo "  3) Install plugin managers and Ranger plugins (TPM, vim-plug, Zinit)"
    echo "  4) Uninstall"
    echo "  5) Exit"
    echo "  6) Link Hyprland, Noctalia and CAVA configs"
    if command_exists pacman; then
      echo "  7) Linux desktop + pacman dependencies"
    fi
  fi
  echo ""
}

run_menu() {
  local choice
  while true; do
    show_menu
    if [[ "$OS" == "macos" ]]; then
      prompt "Select an option [1-6]:"
      read_input choice
      case "$choice" in
      1) ensure_prereqs; run_full_install; return ;;
      2) ensure_prereqs; run_custom_install; return ;;
      3) run_plugin_managers_only; return ;;
      4) run_fonts_only;           return ;;
      5) run_uninstall;            return ;;
      6) info "Exiting..."; exit 0 ;;
      *) warn "Invalid option, please try again" ;;
      esac
    else
      prompt "Select an option:"
      read_input choice
      case "$choice" in
      1) run_minimal_install;               return ;;
      2) WITH_DEPS=1; run_minimal_install;  return ;;
      3) run_plugin_managers_only;          return ;;
      4) run_uninstall;                     return ;;
      5) info "Exiting..."; exit 0 ;;
      6) run_desktop_install; return ;;
      7) WITH_DEPS=1; run_desktop_install; return ;;
      *) warn "Invalid option, please try again" ;;
      esac
    fi
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────────────────────

# GNU Stow is the one true hard requirement: without it nothing can be linked.
# git is only needed to *obtain* the repo, and fetch_dotfiles can fall back to a
# tarball, so it is not required when a checkout already exists.
#
# Checks run after argument parsing so that --with-deps gets a chance to install
# them first. That ordering is what makes `curl … | bash -s -- --minimal
# --with-deps` work on a host that has neither.
ensure_prereqs() {
  # A checkout that already exists needs no fetch tool at all.
  if [[ ! -d "$DOTFILES_DIR" ]] \
     && ! command_exists git && ! command_exists curl && ! command_exists wget; then
    error "Need git, curl or wget to fetch the dotfiles — install one, e.g.: sudo apt-get install -y git"
  fi

  if ! command_exists stow; then
    warn "GNU Stow is required but not installed"
    if [[ "${OS:-}" == "macos" ]]; then
      info "Install it with:  brew install stow"
    elif command_exists pacman; then
      info "Install it with: sudo pacman -S stow"
    elif is_apt_host; then
      info "Install it with:  sudo apt-get install -y stow"
      info "Or re-run with:   --minimal --with-deps  (installs dependencies for you)"
    fi
    exit 1
  fi
}

# Read-only checks. Keep going after failures so one run reports every issue.
doctor_failure() {
  printf '[FAIL] %s\n' "$1"
  failures=$((failures + 1))
}

doctor_syntax() {
  local file="$1"
  shift
  if ! command_exists "$1"; then
    warn "Skipping $file syntax check ($1 missing)"
  elif ! "$@" "$file"; then
    doctor_failure "Invalid syntax in $file"
  fi
}

# A package may be linked as a directory or as individual files. Ignore
# unrelated, locally managed directories unless a profile was requested.
doctor_has_links() {
  local src="$1" target="$2" file rel
  [[ -L "$target" || "$target" -ef "$src" ]] && return 0
  [[ -d "$target" && -d "$src" ]] || return 1
  while IFS= read -r -d '' file; do
    rel=${file#"$src"/}
    [[ -L "$target/$rel" || "$target/$rel" -ef "$file" ]] && return 0
  done < <(find "$src" \( -name plugins -o -name __pycache__ \) -prune -o -type f -print0)
  return 1
}

run_doctor() {
  local profile="$1" packages package src target file rel tool before
  local failures=0 checked=0 desktop=0 shells=0 files
  case "$profile" in
    "") packages="$PACKAGES_CLI $PACKAGES_TERMINALS ${PACKAGES_DESKTOP[*]}" ;;
    minimal) packages="$PACKAGES_MINIMAL" ;;
    desktop) packages="${PACKAGES_DESKTOP[*]}" ;;
    *) error "Use --doctor alone or with --desktop or --minimal" ;;
  esac
  [[ -f "$DOTFILES_DIR/.stowrc" ]] || error "No checkout at $DOTFILES_DIR"
  command_exists stow || doctor_failure "GNU Stow is missing"
  if [[ -d "$DOTFILES_DIR/.git" || -f "$DOTFILES_DIR/.git" ]]; then
    if ! command_exists git; then
      warn "Git missing, skipping hook check"
    elif [[ "$(git -C "$DOTFILES_DIR" config --get core.hooksPath || true)" != .githooks ||
            ! -x "$DOTFILES_DIR/.githooks/pre-commit" ]]; then
      warn "Repository pre-commit hook is inactive"
    fi
    command_exists gitleaks || warn "Gitleaks missing, secret scanning unavailable"
  fi

  local toml=0
  if python3 -I -c 'import tomllib' 2>/dev/null; then
    toml=1
  else
    warn "Skipping TOML checks (requires Python 3.11+)"
  fi
  for package in $packages; do
    src="$DOTFILES_DIR/$package/.config/$package"
    target="$HOME/.config/$package"
    if [[ -z "$profile" ]] && ! doctor_has_links "$src" "$target"; then
      continue
    fi
    checked=$((checked + 1))
    before=$failures
    case "$package" in
      hypr|noctalia) desktop=1 ;;
      bash|zsh|fish|vim|tmux) shells=1 ;;
    esac
    if [[ ! -d "$src" ]]; then
      doctor_failure "Missing package source: $src"
      continue
    fi
    if [[ ! -d "$target" ]]; then
      doctor_failure "Missing or broken directory: $target"
      continue
    fi
    files=0
    # Compare file identity so a folded Stow directory also passes.
    while IFS= read -r -d '' file; do
      files=$((files + 1))
      rel=${file#"$src"/}
      if [[ ! "$target/$rel" -ef "$file" ]]; then
        doctor_failure "Expected $target/$rel to link to $file"
      fi
      case "$file" in
        */bash/bashrc) doctor_syntax "$file" bash -n ;;
        */zsh/aliases.sh) doctor_syntax "$file" bash -n; doctor_syntax "$file" zsh -fn ;;
        */zsh/zshrc|*/zsh/.zprofile|*.zsh|*/zsh/functions/*) doctor_syntax "$file" zsh -fn ;;
        *.fish) doctor_syntax "$file" fish -N -n ;;
        *.lua) doctor_syntax "$file" luac -p ;;
        */screensaver.sh) doctor_syntax "$file" sh -n ;;
        *.sh) doctor_syntax "$file" bash -n ;;
        *.toml)
          if [[ "$toml" == 1 ]]; then
            doctor_syntax "$file" python3 -I -c 'import sys,tomllib; tomllib.load(open(sys.argv[1],"rb"))'
          fi ;;
      esac
    done < <(find "$src" \( -name plugins -o -name __pycache__ \) -prune -o -type f -print0)
    if [[ $files == 0 ]]; then doctor_failure "No config files found in $src"; fi
    if [[ $before == "$failures" ]]; then success "$package"; fi
  done

  if [[ $shells == 1 ]]; then
    for file in $WRAPPER_FILES; do
      if [[ "$profile" == minimal || -e "$HOME/$file" || -L "$HOME/$file" ]]; then
        cmp -s "$DOTFILES_DIR/$file" "$HOME/$file" || warn "$HOME/$file missing or customized"
      fi
    done
    report_capabilities
  fi
  if [[ $desktop == 1 ]]; then
    for tool in Hyprland hyprctl noctalia ghostty cmatrix cava python3 systemd-run systemctl busctl wpctl firefox xdg-open; do
      command_exists "$tool" || warn "Desktop command missing: $tool"
    done
  fi
  if [[ $checked == 0 ]]; then warn "No managed config directories found. Try --doctor --minimal or --doctor --desktop."; fi
  info "Checked $checked packages, $failures failures"
  [[ $failures == 0 ]]
}

main() {
  show_banner
  detect_os

  info "Detected OS: $OS"

  # CLI argument handling. A loop rather than a single `case` so modifiers like
  # --with-deps can be combined with an action flag.
  local doctor=0
  ACTION=""
  WITH_DEPS=0
  while [[ $# -gt 0 ]]; do
    case "$1" in
    --doctor)         doctor=1 ;;
    --desktop)        ACTION="desktop" ;;
    --full | -f)      ACTION="full" ;;
    --minimal | -m)   ACTION="minimal" ;;
    --custom | -c)    ACTION="custom" ;;
    --plugins | -p)   ACTION="plugins" ;;
    --fonts)          ACTION="fonts" ;;
    --uninstall | -u) ACTION="uninstall" ;;
    --with-deps)      WITH_DEPS=1 ;;
    --help | -h)      ACTION="help" ;;
    *) error "Unknown option: $1 (see --help)" ;;
    esac
    shift
  done

  if [[ $doctor == 1 && "$ACTION" != help ]]; then
    if [[ $WITH_DEPS == 1 ]]; then warn "--doctor ignores --with-deps"; fi
    run_doctor "$ACTION"
    return
  fi

  if [[ "$WITH_DEPS" == "1" && "$ACTION" != "minimal" && "$ACTION" != "desktop" ]]; then
    warn "--with-deps applies to --minimal or --desktop. Ignoring it."
  fi

  # Check platform restrictions before installing anything.
  case "$ACTION" in
  full | custom | fonts) require_macos ;;
  esac

  # Dependency installers check Stow after installing it. The menu defers
  # checks until an action is selected.
  case "$ACTION" in
  help | fonts | plugins | desktop | "") : ;;
  minimal) [[ "$WITH_DEPS" == "1" ]] || ensure_prereqs ;;
  *) ensure_prereqs ;;
  esac

  case "$ACTION" in
  desktop)   run_desktop_install;      exit 0 ;;
  full)      run_full_install;         exit 0 ;;
  minimal)   run_minimal_install;      exit 0 ;;
  custom)    run_custom_install;       exit 0 ;;
  plugins)   run_plugin_managers_only; exit 0 ;;
  fonts)     run_fonts_only;           exit 0 ;;
  uninstall) run_uninstall;            exit 0 ;;
  help)
    # $0 is "bash" when piped, which would render a misleading usage line.
    local invocation="$0"
    [[ -z "$SCRIPT_DIR" ]] && invocation="curl -fsSL <url>/setup.sh | bash -s --"
    echo "Usage: $invocation [OPTION]"
    echo ""
    echo "macOS (workstation):"
    echo "  --full, -f      all CLI configs + plugin managers + fonts"
    echo "  --custom, -c    Select specific packages to stow"
    echo "  --fonts         Install fonts from reference/fonts/"
    echo ""
    echo "Linux desktop:"
    echo "  --desktop       Link Hyprland, Noctalia and CAVA configs only"
    echo ""
    echo "Linux (server over SSH) — also works on macOS:"
    echo "  --minimal, -m   Stow the headless set + download Ranger plugins, no prompts"
    echo ""
    echo "Both:"
    echo "  --plugins, -p   Install TPM, vim-plug, Zinit and pinned Ranger plugins"
    echo "  --uninstall, -u Remove dotfile symlinks and plugin managers"
    echo "  --doctor        Check existing configs or pair with --minimal or --desktop"
    echo "  --help, -h      Show this help message"
    echo ""
    echo "Modifiers:"
    echo "  --with-deps     With --desktop, install missing packages via pacman."
    echo "                  With --minimal, also apt-install what the host's repos"
    echo "                  provide (needs root or sudo). Availability is probed,"
    echo "                  so anything missing is reported and skipped."
    echo ""
    echo "Environment:"
    echo "  DOTFILES_DIR     Where to place/find the checkout (default: ~/Projects/dotfiles)"
    echo "  DOTFILES_BRANCH  Branch for new clones and tarballs (default: main)"
    echo ""
    echo "Bootstrap on a bare host (no clone, no SSH key, git optional):"
    echo "  curl -fsSL https://raw.githubusercontent.com/$DOTFILES_SLUG/$DOTFILES_BRANCH/setup.sh \\"
    echo "    | bash -s -- --minimal --with-deps"
    echo ""
    echo "  The repo is fetched automatically: SSH clone if a key works, else"
    echo "  HTTPS, else a tarball when git is unavailable. It must stay on disk —"
    echo "  stow creates symlinks that point into it."
    echo ""
    echo "Package groups:"
    echo "  CLI:       $PACKAGES_CLI"
    echo "  Minimal:   $PACKAGES_MINIMAL"
    echo "  Terminals: $PACKAGES_TERMINALS"
    echo "  Desktop:   ${PACKAGES_DESKTOP[*]}"
    echo "  Pacman:    ${PACMAN_DEPS_DESKTOP[*]}"
    echo ""
    echo "Without options, an interactive menu is shown."
    echo "--minimal and --desktop run without setup prompts."
    exit 0
    ;;
  esac

  # Interactive mode
  run_menu

  echo ""
  echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo -e "${GREEN}Done!${NC}"
  echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
  echo ""
  echo -e "${CYAN}Next steps:${NC}"
  echo "  - Restart your terminal or source your shell config"
  echo "  - Start tmux and press <prefix>+I to install plugins"
  echo ""
}

if [[ -z "${BASH_SOURCE[0]:-}" || "${BASH_SOURCE[0]:-}" == "$0" ]]; then
  main "$@"
fi
