# Ranger plugins

[Setup guide](../README.md#plugin-managers) · [Ranger shortcuts](../KEYBINDINGS.md#ranger)

## Installation

To install just the four Ranger plugins, run
`bash ranger/.config/ranger/install-plugins.sh` from this repository, then restart
Ranger. The installer puts plugins in `~/.config/ranger/plugins/`, or
`$XDG_CONFIG_HOME/ranger/plugins/` when that variable is an absolute path.
This works whether Stow links the whole Ranger directory or individual files.

The four plugins are pinned to reviewed commits of
[cdump/ranger-devicons2](https://github.com/cdump/ranger-devicons2),
[MuXiu1997/ranger-fzf-filter](https://github.com/MuXiu1997/ranger-fzf-filter),
[jchook/ranger-zoxide](https://github.com/jchook/ranger-zoxide), and
[maximtrp/ranger-archives](https://github.com/maximtrp/ranger-archives). The installer never
updates or overwrites existing clones. Review upstream code before changing pins
and manually updating clean clones. Select a Nerd Font for icons; Dracula stays
unchanged. Without devicons2, Ranger uses its default filename display.
Server installs also run the installer; plugin shortcuts require the corresponding
plugin. Uninstall does not delete clones automatically.

## Filtering and navigation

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

## Archives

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
