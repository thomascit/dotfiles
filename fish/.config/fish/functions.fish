# Each LazyGit session gets its own directory handoff, even across tmux panes.
function lg
    set -l tmpdir /tmp
    if test -n "$TMPDIR"
        set tmpdir "$TMPDIR"
    end
    set -lx LAZYGIT_NEW_DIR_FILE (mktemp "$tmpdir/lazygit.XXXXXXXX"); or return 1
    command lazygit $argv
    set -l result $status
    if test $result -eq 0; and test -s "$LAZYGIT_NEW_DIR_FILE"
        set -l dir (cat "$LAZYGIT_NEW_DIR_FILE")
        if test -d "$dir"
            cd -- "$dir"; or set result $status
        end
    end
    command rm -f -- "$LAZYGIT_NEW_DIR_FILE"
    return $result
end

# Ranger wrapper: follow the last visited directory on exit.
function f
    set -l tmpdir /tmp
    if set -q TMPDIR
        set tmpdir "$TMPDIR"
    end
    set -l dirfile (mktemp "$tmpdir/ranger-cd.XXXXXXXX"); or return 1
    command ranger --choosedir="$dirfile" $argv
    if test -s "$dirfile"
        read -l dir < "$dirfile"
        if test -d "$dir"
            cd -- "$dir"
        end
    end
    command rm -f -- "$dirfile"
end
