<div align="center">

<pre>
 ██████╗  ██████╗ ████████╗███████╗██╗██╗     ███████╗███████╗
 ██╔══██╗██╔═══██╗╚══██╔══╝██╔════╝██║██║     ██╔════╝██╔════╝
 ██║  ██║██║   ██║   ██║   █████╗  ██║██║     █████╗  ███████╗
 ██║  ██║██║   ██║   ██║   ██╔══╝  ██║██║     ██╔══╝  ╚════██║
 ██████╔╝╚██████╔╝   ██║   ██║     ██║███████╗███████╗███████║
 ╚═════╝  ╚═════╝    ╚═╝   ╚═╝     ╚═╝╚══════╝╚══════╝╚══════╝
</pre>

### Personal Development Environment Configuration

> _Dotfiles for developers who appreciate clean configs, powerful tools, and the Dracula aesthetic._

[![Theme: Dracula](https://img.shields.io/badge/Theme-Dracula-bd93f9?style=flat-square)](https://draculatheme.com)
[![Platform: macOS](https://img.shields.io/badge/Platform-macOS-000000?style=flat-square&logo=apple&logoColor=white)](https://www.apple.com/macos/)
[![Desktop: Hyprland](https://img.shields.io/badge/Desktop-Hyprland-50FA7B?style=flat-square&logo=linux&logoColor=black)](#linux-desktop-install)
[![Servers: Linux over SSH](https://img.shields.io/badge/Servers-Linux_over_SSH-FCC624?style=flat-square&logo=linux&logoColor=black)](#linux-server-install)
[![Manager: GNU Stow](https://img.shields.io/badge/Manager-GNU_Stow-4EAA25?style=flat-square)](https://www.gnu.org/software/stow/)

</div>

---

## Platform Model

| Host | Role | What gets installed |
|---|---|---|
| **macOS** | Workstation | CLI configs, fonts and optional terminal configs |
| **Linux** | Server, used over SSH | Only headless tools: shells, tmux, vim and CLI utilities (`--minimal`) |
| **Linux** | [Hyprland desktop](#linux-desktop-install) | Hyprland, Noctalia and CAVA configs (`--desktop`) |

The `linux-final` tag retains the earlier rofi, wofi and Neovim configs.

## Prerequisites

- `gnu stow` — the only hard requirement; nothing can be linked without it
- `git` — needed only to *obtain* the repo, and only if you don't already have a
  checkout. `setup.sh` falls back to a tarball download when git is absent.

On macOS, install GNU Stow before running setup. On a
Linux server, `--minimal --with-deps` apt-installs the headless tool set (see
[Linux Server Install](#linux-server-install)). On Arch Linux and EndeavourOS,
`--desktop --with-deps` installs desktop packages through pacman.

The shell configuration guards the optional tools it uses, so a missing tool degrades that feature rather than breaking the shell.

**Current shell:** `zsh`

## Quick Start

**macOS** (install [Homebrew](https://brew.sh) first):

```sh
brew install stow git
git clone git@github.com:thomascit/dotfiles.git ~/Projects/dotfiles
~/Projects/dotfiles/setup.sh          # interactive menu
```

**Linux desktop** — run `./setup.sh --desktop` from the checkout. See [Linux Desktop Install](#linux-desktop-install) for dependencies and local settings.

**Linux server**, straight over SSH — see [Linux Server Install](#linux-server-install):

```sh
curl -fsSL https://raw.githubusercontent.com/thomascit/dotfiles/main/setup.sh \
  | bash -s -- --minimal --with-deps
```

### Bootstrap without cloning

On a fresh machine you can pipe the script straight from GitHub — it fetches the
repo itself:

```sh
curl -fsSL https://raw.githubusercontent.com/thomascit/dotfiles/main/setup.sh \
  | bash -s -- --minimal --with-deps
```

The `-s --` is required: it tells `bash` to read the script from stdin and pass
the remaining words through as arguments.

**The repo still ends up on disk.** Stow works by creating symlinks that point
into the checkout, so it has to stay where it lands — `~/Projects/dotfiles` by
default, or wherever `DOTFILES_DIR` points. "Without cloning" means you don't
have to clone it *yourself*, not that nothing is written.

How the repo is obtained, in order — whichever works first wins:

| Method | Requires | Result |
|---|---|---|
| SSH clone | git + an SSH key on the host | full checkout, push access |
| HTTPS clone | git | full checkout, read-only remote |
| Tarball | curl or wget, and tar | plain directory, no `.git` |

So a box with no SSH key still works, and a box with no git at all still works.
Setup reuses an existing tarball install. To update it, move the old directory aside and bootstrap again at the same path.

Environment overrides:

| Variable | Default | Purpose |
|---|---|---|
| `DOTFILES_DIR` | `~/Projects/dotfiles` | where the checkout goes |
| `DOTFILES_BRANCH` | `main` | Branch for new SSH clones, HTTPS clones and tarballs. Existing checkouts keep their current branch. |

`DOTFILES_DIR` takes precedence over everything, including the script's own
location, so you can point a run at an alternate checkout deliberately.

## Setup Script

Setup stows configs, installs plugin managers and copies fonts. Custom installs
offer wrappers only for the selected Bash, Zsh and Vim packages. On macOS,
setup can install Atuin through Homebrew if it is missing.

```sh
# macOS only — refused on Linux
./setup.sh --full       # all CLI configs + plugin managers + fonts
./setup.sh --custom     # Select specific packages to stow
./setup.sh --fonts      # Install fonts from reference/fonts/

# Linux desktop
./setup.sh --desktop              # Link only hypr, noctalia and cava
./setup.sh --desktop --with-deps  # Install missing desktop packages via pacman

# Linux server (also works on macOS)
./setup.sh --minimal    # Headless configs + Ranger plugins, no prompts

# Both
./setup.sh --plugins    # Install TPM, vim-plug, Zinit and pinned Ranger plugins
./setup.sh --uninstall  # Remove dotfile symlinks and plugin managers
./setup.sh --doctor     # Check the current installation without making changes
./setup.sh --help       # Show help and package lists
```

Run with no flags for an interactive menu. Both `--minimal` and `--desktop`
run without setup prompts.

## Linux Desktop Install

This setup uses Hyprland's Lua configuration (tested on 0.57.2) and Noctalia
5.8.0. Plain `--desktop` requires GNU Stow and assumes you install the apps yourself.

On Arch Linux or EndeavourOS with an up-to-date system, run
`./setup.sh --desktop --with-deps` as your normal user. Setup checks for
Git, Stow, Gitleaks, Hyprland, Noctalia, xdg-desktop-portal-hyprland,
Ghostty, CMatrix, CAVA, Python, WirePlumber, Firefox, xdg-utils and ttf-jetbrains-mono-nerd. It requests
only missing packages from configured repositories using `pacman -S --needed`.
Review the transaction at the pacman prompt. If a package is unavailable or
installation fails, setup stops before linking configs. No AUR helper is required.

The terminal and screensaver use Ghostty. The screensaver also needs
`cmatrix`, Python 3 and a systemd user session. The browser shortcut launches Firefox.
`Super+Shift+F` opens your home directory in the default file manager via `xdg-open`.

From the checkout, preview the links and then install them. Back up and move
any conflicting files first. Stow leaves existing files in place on conflict.

```sh
stow -nv --no-folding hypr noctalia cava
./setup.sh --desktop
```

| Live file | Purpose |
|---|---|
| `~/.config/hypr/hyprland.lua` | Starts Noctalia at login and defines ten persistent workspaces and [shortcuts](KEYBINDINGS.md#hyprland-and-noctalia) |
| `~/.config/fontconfig/conf.d/60-jetbrains-mono.conf` | JetBrainsMono Nerd Font for sans-serif and monospace text |
| `~/.config/noctalia/idle.toml` | Starts the screensaver after 5 minutes and turns the display off after 15 minutes |
| `~/.config/noctalia/screensaver.sh` | Runs transparent fullscreen CMatrix without locking the session |
| `~/.config/noctalia/desktop.toml` | Dracula theme, bar, workspace colors, media controls, window switcher and dock |
| `~/.config/cava/config` | Dracula colors and audio input for the CAVA visualizer |

Press `Super+Shift+M` to start CMatrix immediately. Move the mouse or press
a key to dismiss it. Press `Super+Shift+C` to open fullscreen CAVA instead.
While that window is fullscreen, Hyprland pauses the screensaver and display
timeout. Press `q` to close CAVA and resume idle timers. Running `cava` in
a regular terminal leaves idle timers alone.

Hold `Alt` and press `Tab` to cycle through the Noctalia carousel in order of
most recent use. Add `Shift` to go backward. Release `Alt` to select a window
or press `Esc` to cancel.

Press `Super+D` to show or hide the dock. Tiled windows make room for the
dock when it appears and reclaim the space when it disappears. Auto-hide is
off by default. Noctalia remembers the dock's visibility on each machine.

Hyprland uses each display's preferred mode and automatic placement. Set your
wallpaper, weather location and monitor-specific widgets in Noctalia on each
machine. Noctalia saves UI changes in `~/.local/state/noctalia/settings.toml`.
These local preferences override the shared defaults and survive uninstall.
To share a change across machines, edit `desktop.toml` and remove any conflicting
local override. Check the merged settings with
`noctalia config export merged --credentials omit`.

Start a new Hyprland session to launch Noctalia. For an already running pair,
use `hyprctl reload` and `noctalia msg config-reload`. To remove just these
links, run `stow -D hypr noctalia cava` from the repo root.

## Linux Server Install

For a Debian or Ubuntu server you reach over SSH. Only things that work inside
an SSH session are installed — no terminal emulators, fonts, GUI apps or
clipboard tools, because all of those live on the SSH client:

```sh
./setup.sh --minimal              # configs + Ranger plugins
./setup.sh --minimal --with-deps  # also apt-install what the repos provide

# Or straight from GitHub on a box with nothing installed yet:
curl -fsSL https://raw.githubusercontent.com/thomascit/dotfiles/main/setup.sh \
  | bash -s -- --minimal --with-deps
```

With `--with-deps`, dependencies are installed *before* the repo is fetched, so
`git` and `stow` can be missing at the start — that is what makes the one-liner
above work on a bare host.

Stows `bash zsh fish tmux vim bat btop eza starship lazygit ranger`. `zsh` is included
even if you never run it, because `bash/bashrc` sources
`~/.config/zsh/aliases.sh`.

Excluded on purpose: `atuin` (absent from Debian 12, and expects a sync
server), `superfile` (not packaged for Debian/Ubuntu), and the terminal
emulator configs (they run on the client).

### Clipboard over SSH (OSC 52)

There is no `xclip` on a server — it would need X forwarding. Instead, the `c`
function and tmux copy mode use **OSC 52**: an escape sequence that asks your
*local* terminal to put text on its clipboard.

```sh
cat ~/.ssh/id_ed25519.pub | c    # copies to your local clipboard
```

tmux forwards it because `tmux.conf` sets `set-clipboard on`. Ghostty and kitty
allow OSC 52 writes by default; payloads are capped at roughly 100 KB.

Automatically downloads the pinned Ranger plugins after linking configs. Git
and network access are required; failed downloads warn without stopping setup.
The fzf-filter and zoxide plugins are skipped when their executables are missing;
`--with-deps` attempts to install those dependencies first.

Skips fonts (glyphs come from your local terminal, not the server) and
TPM / vim-plug / Zinit. Add those later with `./setup.sh --plugins`.

Also skips the git pre-commit hook: a server checkout is read-only in practice,
so a secret scan there has nothing to scan.

`--with-deps` needs root or `sudo`. It probes `apt-cache policy` for each
package and installs only what your host's repos actually carry, reporting the
rest — so it degrades on older releases instead of failing.

### Binary names differ on Debian/Ubuntu

Two packages install under a different name than upstream:

| apt package | binary |
|---|---|
| `bat` | `batcat` |
| `fd-find` | `fdfind` |

The shell configs alias `fd` to `fdfind`; use `batcat` explicitly on these hosts
(`cat` is not overridden). Aliases do not provide executables to scripts or
tmux popups, so `--minimal` also links `~/.local/bin/fd` to `fdfind` when
`fdfind` is installed and `fd` is missing from PATH.

### Updating a server install

```sh
git -C ~/Projects/dotfiles pull        # git checkout (SSH or HTTPS)
```

For a tarball install there is no `.git`, so re-run the bootstrap one-liner
instead.

**Edited files take effect immediately** — stow symlinks point *into* the
checkout, so pulling is enough. You only need to re-run `--minimal` when a whole
new *package* is added, since that needs a new symlink.

### Read-only vs push access

A keyless host falls back to an HTTPS clone, which is read-only. That is usually
what you want on a server: edit on your workstation, pull on the server, no
credentials stored on the box.

To push from it later, add an SSH key to the host, register it with GitHub
(a per-repo deploy key with write access keeps the blast radius small), then:

```sh
git -C ~/Projects/dotfiles remote set-url origin git@github.com:thomascit/dotfiles.git
```

### Tool availability by release

Verified against the Debian and Ubuntu archives. The configs guard for every
tool below, so an absent one is a missing feature, never a broken shell.

| Tool | Debian 12 | Debian 13 | Ubuntu 24.04 | Ubuntu 26.04 |
|---|---|---|---|---|
| `bash` `zsh` `vim` `git` `stow` | ✅ | ✅ | ✅ | ✅ |
| `tmux` | 3.3a | 3.5a | 3.4 | ✅ |
| `fish` | 3.6 | 4.0 | 3.7 | 4.x |
| `bat` (binary `batcat`) | 0.22 | 0.25 | ✅ | ✅ |
| `fd-find` (binary `fdfind`) | 8.6 | 10.2 | ✅ | ✅ |
| `ripgrep` | 13.0 | 14.1 | ✅ | ✅ |
| `btop` | 1.2 | 1.3 | ✅ | ✅ |
| `fzf` | 0.38 | 0.60 | 0.44 | ✅ |
| `zoxide` | 0.4 | 0.9 | 0.9 | ✅ |
| `eza` | ❌ | 0.21 | 0.18 | 0.23 |
| `starship` | ❌ | 1.22 | ❌ | 1.22 |
| `atuin` | ❌ | 18.6 | ❌ | ✅ |
| `lazygit` | ❌ | 0.50 | ❌ | 0.57 |
| `ranger` | ✅ | ✅ | ✅ | ✅ |

Debian 13 or Ubuntu 26.04 gives you nearly everything. On Debian 12 you lose
`starship`, `eza` and `lazygit` — the prompt falls back to plain and `ls`
stays as the coreutils version. `cat` is never overridden on any platform.

`ncurses-term` is installed alongside: it provides the `tmux-256color` terminfo
entry that `tmux.conf` asks for. Without it tmux would refuse to start, though
the config also falls back to `screen-256color` as a second line of defence.

## What's Inside

| Package | Description |
|---------|-------------|
| `alacritty` | Terminal emulator with Dracula theme |
| `atuin` | Shell history sync and search |
| `bash` / `zsh` / `fish` | Shells with VI mode, Starship prompt, Zoxide, shared aliases |
| `bat` | Syntax-highlighted file viewer (invoke `bat` or `batcat`; `cat` is unchanged) |
| `btop` | Resource monitor |
| `cava` | Dracula audio visualizer for PulseAudio or PipeWire with pipewire-pulse. Run `cava` during playback and press `q` to quit. |
| `eza` | Modern ls replacement with icons and Git status |
| `ghostty` | Fast GPU-accelerated terminal |
| `hypr` | Hyprland Lua configuration and desktop shortcuts |
| `kitty` | GPU-based terminal emulator |
| `lazygit` | Terminal UI for Git |
| `noctalia` | Desktop shell, bar, dock and idle behaviors |
| `ranger` | Terminal file manager with Dracula colors and Vim-style navigation |
| `starship` | Fast, customizable shell prompt |
| `superfile` | Modern terminal file manager (`spf`) with Dracula theme |
| `tmux` | Terminal multiplexer with TPM plugins and Dracula theme |
| `vim` | Vim with vim-plug and Dracula theme (`$EDITOR`) |

### Reference Files (not stowed)

| File | Description |
|------|-------------|
| `reference/fonts/` | JetBrainsMono Nerd Font |
| `reference/vimium/` | Vimium browser extension settings (Dracula theme + custom keymaps) |


## Theme

Dracula across the board — vim, fish, tmux, terminals, ranger, fzf. See https://draculatheme.com.

## Fonts

Install JetBrainsMono Nerd Font on the machine running your terminal.
SSH hosts use the client’s fonts.

- **macOS** — `./setup.sh --fonts` copies the bundled font into `~/Library/Fonts`.
- **Arch Linux and EndeavourOS** — `sudo pacman -S --needed ttf-jetbrains-mono-nerd` installs the font family.
- **Other Linux desktops** — copy the bundled Mono face into your user font directory.

```sh
mkdir -p ~/.local/share/fonts
cp reference/fonts/JetBrainsMonoNerdFontMono-Regular.ttf ~/.local/share/fonts/
fc-cache -f ~/.local/share/fonts
```

Alacritty and Kitty request `JetBrainsMono Nerd Font Mono`. Ghostty requests
`JetBrainsMono Nerd Font`. If you installed only the bundled face, select
`JetBrainsMono Nerd Font Mono` in Ghostty.

## Plugin Managers

Use `./setup.sh --plugins` or the macOS full install while online. Zsh and
Vim skip missing plugins at startup. Rerun `--plugins` after adding a Zsh
plugin or recovering from an interrupted download.

| Tool | Manager | Notes |
|------|---------|-------|
| Vim | vim-plug | Run `:PlugInstall` in Vim to fetch missing plugins |
| Zsh | Zinit | Setup installs the plugins listed in `zsh/.config/zsh/plugins.zsh` |
| Tmux | TPM | Press `<prefix>+I` to install plugins after first launch |
| Ranger | Pinned Git clones | devicons2, fzf-filter, zoxide and archives; installed by full / server install / `--plugins` |

To install just the four Ranger plugins, run
`bash ranger/.config/ranger/install-plugins.sh` from this repository, then restart
Ranger. Ignored clones are pinned to reviewed commits of
[cdump/ranger-devicons2](https://github.com/cdump/ranger-devicons2),
[MuXiu1997/ranger-fzf-filter](https://github.com/MuXiu1997/ranger-fzf-filter),
[jchook/ranger-zoxide](https://github.com/jchook/ranger-zoxide), and
[maximtrp/ranger-archives](https://github.com/maximtrp/ranger-archives). The installer never
updates or overwrites existing clones. Review upstream code before changing pins
and manually updating clean clones. Select a Nerd Font for icons; Dracula stays
unchanged. Without devicons2, Ranger uses its default filename display.
Server installs also run the installer; plugin shortcuts require the corresponding
plugin. Uninstall does not delete clones automatically.

`fzf` and `zoxide` must be on PATH; the installer skips a new plugin download
when its required executable is missing. Keep `zoxide` installed while its plugin
is present: the directory-change hook invokes it and records visits in your
shared zoxide database. Interactive `zi` also needs `fzf`. No dependencies are
installed by this script. `zf` filters the current directory live (not recursive);
Escape cancels, or use `:fzf_filter` with no query to clear an accepted filter.
Filters persist per directory unless `clear_filters_on_dir_change` is enabled
(Ranger defaults it to false).
`cz` prefills `:z ` for a directory query; `cZ` runs `:zi` interactively.
Default `f` and `/` are preserved. oscyank and quit_cd_wd are not installed.

Archives use external tools detected at runtime, e.g. `zip`/`unzip` and
`tar`/`gzip`; `7z`/`7zz`/`7za`, `rar`/`unrar` and other compressors add formats.
Python 3.9+ is needed for all plugin features. No archive tools are installed by
the installer. Mark archive(s), or highlight one with no marks, then press `ex`
and Enter (`:extract`) to extract here; `:extract "output directory"` chooses an
output directory. This argument is **not** an archive filename. `:extract_to_dirs`
extracts each selected archive into its own subdirectory; `:extract_raw FLAGS`
passes archiver-specific flags. Extraction clears Ranger's copy/cut buffer.

Mark files/directories, then press `ec`, enter `files.zip` or `files.tar.gz`, and
Enter (`:compress files.zip`). Syntax: `:compress [FLAGS] [FILENAME.EXT]`, e.g.
`:compress -9 "my files.zip"`. Bare `:compress` uses the current directory's name
plus `.zip`; quote names containing spaces. Operations run through Ranger's task
queue. Extract only trusted archives into an appropriate directory: member-path
safety and overwrite behavior depend on the external archiver, not a sandbox.

## Keybindings

See [`KEYBINDINGS.md`](KEYBINDINGS.md) for a full reference of all custom keybindings across every tool.

- [Package manager shortcuts](KEYBINDINGS.md#package-manager-shortcuts) — interactive installs and removals in Bash, Zsh and Fish
- [Hyprland and Noctalia](KEYBINDINGS.md#hyprland-and-noctalia) — window switching, dock visibility, workspaces, media controls and the screensaver
- [`tmux/TMUX.md`](tmux/TMUX.md) — Tmux prefix bindings and shell aliases
- [`zsh/ZSH.md`](zsh/ZSH.md) — Zsh aliases, functions, and plugins

### tmux sessions

Press `Ctrl+Space`, release it, then press one of these keys.

| Key | Action |
|---|---|
| `s` | Open the session picker. Press `Enter` to switch, `Ctrl+X` to kill the highlighted session immediately, or `Esc` to cancel. |
| `$` | Edit the current session name. |
| `Ctrl+S` | Rename the session to the active pane’s directory name. The name stays fixed when you change directories. |

tmux uses the Dracula theme for fzf popups when it starts without
`FZF_DEFAULT_OPTS` or `FZF_DEFAULT_OPTS_FILE`. If either is set, tmux keeps
your fzf settings.

## Uninstall

```sh
./setup.sh --uninstall
```

Options:
- **Full**: Unstow all packages + remove wrapper files + remove plugin managers
- **Unstow only**: Remove symlinks only
- **Remove plugins only**: Remove TPM, vim-plug, Zinit
- **Remove wrappers only**: Remove `.bashrc`, `.zshrc`, `.vimrc` from `$HOME`

Setup leaves existing symlinks at these three paths untouched, including
dangling links. It backs up regular files before installing wrappers.
Uninstall removes a wrapper only when it matches the copy in the checkout
and restores the original regular `.backup` file when available.

## Installation health

Run `./setup.sh --doctor` to check linked packages in this checkout. It
recognizes Stow directory links and individual file links. Use a profile to
catch entirely missing packages too.

```sh
./setup.sh --doctor --minimal  # Check the full headless package set
./setup.sh --doctor --desktop  # Check Hyprland, Noctalia and CAVA
```

The doctor runs offline without installing packages or reloading the desktop.
Missing Stow, missing package directories in a requested profile, incorrect
links and syntax errors return a nonzero exit status. It checks shell scripts,
Lua and TOML when their parsers are installed (Python 3.11+ for TOML).
Optional commands, wrapper differences, skipped checks and Git hook issues
are informational. Syntax checks do not validate application-specific settings.

## Troubleshooting

**Stow conflicts with existing files?**
Setup checks each package group together. A missing package or link conflict
stops setup with a nonzero exit status. Previously completed groups stay in
place. Move the conflicting file or directory to a safe backup location,
then rerun the same setup command. For example, for a server install:
```sh
mv ~/.config/vim ~/.config/vim.bak
./setup.sh --minimal
```

**Ignore rules not taking effect?**
Stow reads `.stowrc` from the **current directory**, not from the directory given
with `-d`. Always run it from the repo root:
```sh
cd ~/Projects/dotfiles && stow -R -t "$HOME" tmux
```
`setup.sh` does this for you.

**Stray `~/TMUX.md` / `~/ZSH.md`?**
Hosts set up before those docs were added to `.stowrc`'s ignore list still have
them symlinked into `$HOME`. Stow no longer manages ignored files, so re-running
setup will not clean them up:
```sh
rm ~/TMUX.md ~/ZSH.md
```

**Stow conflicts with existing symlinks pointing elsewhere?**
Unstow the package first to clean up, then restow:
```sh
stow -D vim && stow vim
```

**Fonts not showing in terminals?**
Follow the [font instructions](#fonts) for the machine running your terminal, then restart the terminal.

**TPM plugins not loading?**
Start tmux and press `<prefix>+I` to install plugins. The prefix is `Ctrl+Space`.

## Regression tests

[GitHub Actions](.github/workflows/regression.yml) checks workflow and config
syntax and runs every `tests/*.sh` script on pushes and pull requests. The job
uses an Arch Linux container. It tests installer behavior in temporary homes
and uses a fake pacman for the desktop dependency tests.

To run the same suites locally on Linux, install Bash, Git, GNU Stow, Gitleaks,
Fish, Zsh and Vim, then run the following loop from the repo root.

```sh
(set -e; for suite in tests/*.sh; do bash "$suite"; done)
```

## Secret Scanning

A `pre-commit` hook in `.githooks/` runs [gitleaks](https://github.com/gitleaks/gitleaks) against staged changes to catch accidentally committed secrets.

The `--desktop`, `--full` and `--custom` installs enable the hook in Git checkouts unless a different hooks path is configured. To activate it manually for this checkout, run

```sh
git config core.hooksPath .githooks
```

Install the scanner:

```sh
brew install gitleaks       # macOS
sudo pacman -S gitleaks     # Arch Linux
```

If `gitleaks` is not on `PATH`, the hook prints a warning and lets the commit proceed. Bypass entirely (not recommended) with `git commit --no-verify`.

## Opencode Agent

This repo ships an [opencode](https://opencode.ai) subagent that knows the stow layout, package groups, and commit conventions used here.

| Item | Value |
|------|-------|
| Agent | `dotfiles-manager` |
| Location | [`.opencode/agents/dotfiles-manager.md`](.opencode/agents/dotfiles-manager.md) |
| Mode | `subagent` |

It handles routine maintenance — adding or editing stow packages, keeping `setup.sh` and the docs in sync, and enforcing secret-safe Git hygiene. It never commits or pushes without being asked.

Only the agent definition is tracked; everything else under `.opencode/` (node_modules, lockfiles, caches) is ignored.

## Notes

- `.stowrc` targets `$HOME` and ignores `reference/`. Run stow from the repo root.
- Wrapper files (`.bashrc`, `.zshrc`, `.vimrc`) live in the repo root and source the actual configs from `~/.config/`.
