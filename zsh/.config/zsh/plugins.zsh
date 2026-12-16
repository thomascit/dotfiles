# Sourced with "load" by zshrc and "install" by setup.sh --plugins.
ZINIT_HOME="$HOME/.local/share/zinit/zinit.git"
[[ -r "$ZINIT_HOME/zinit.zsh" ]] || return 0
source "$ZINIT_HOME/zinit.zsh" || return 1
autoload -Uz _zinit
(( ${+_comps} )) && _comps[zinit]=_zinit

# Zinit clones missing directories on load. Only setup may trigger that path.
() {
    local plugin plugin_dir theme_dir
    local -i failed=0
    for plugin in \
        zdharma-continuum/fast-syntax-highlighting \
        zsh-users/zsh-autosuggestions \
        zsh-users/zsh-completions \
        jeffreytse/zsh-vi-mode \
        hlissner/zsh-autopair
    do
        plugin_dir="${ZINIT[PLUGINS_DIR]}/${plugin/\//---}"
        [[ $1 == install || -d $plugin_dir ]] || continue

        # Fast Syntax Highlighting downloads its secondary theme on a cache
        # miss. Seed the cache from the plugin without replacing user themes.
        if [[ $plugin == */fast-syntax-highlighting && -d $plugin_dir ]]; then
            theme_dir=${FAST_WORK_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/fast-syntax-highlighting}
            [[ -w $theme_dir ]] || theme_dir=${XDG_CACHE_HOME:-$HOME/.cache}/fsh
            if [[ ! -e $theme_dir/secondary_theme.zsh ]]; then
                mkdir -p "$theme_dir" &&
                    cp -n "$plugin_dir/share/free_theme.zsh" "$theme_dir/secondary_theme.zsh" || continue
            fi
        fi
        zinit light "$plugin" || failed=1
    done
    return $failed
} "$1"
