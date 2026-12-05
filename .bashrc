# shellcheck shell=bash
##############################
# Minimal bashrc (zsh is primary shell)
##############################

_dotfiles_mise_shims="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}/shims"
if [ -d "$_dotfiles_mise_shims" ] && [[ ":$PATH:" != *":$_dotfiles_mise_shims:"* ]]; then
    export PATH="$_dotfiles_mise_shims:$PATH"
fi
unset _dotfiles_mise_shims

export EDITOR="vi"
command -v nvim >/dev/null 2>&1 && export EDITOR="nvim"

##############################
# Aliases
##############################
alias c='clear'
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias grep='grep --color=auto'
command -v nvim >/dev/null 2>&1 && alias vi='nvim'
alias x='exit'

# Git
alias gs='git status -sb'
alias gb='git branch -vv'
alias gf='git fetch --all --prune'
alias gch='git checkout'
alias gaa='git add -A'
alias gd='git diff'
alias gpush='git push'
alias gpull='git pull --prune'

##############################
# Functions
##############################
h() {
    history | grep -- "${1:-}"
}

_clipboard_copy() {
    if [[ "$(uname)" == "Darwin" ]]; then
        pbcopy
    elif [[ -n "${WAYLAND_DISPLAY:-}" ]] && command -v wl-copy >/dev/null 2>&1; then
        wl-copy
    elif [[ -n "${DISPLAY:-}" ]] && command -v xclip >/dev/null 2>&1; then
        xclip -selection clipboard
    elif [[ -n "${DISPLAY:-}" ]] && command -v xsel >/dev/null 2>&1; then
        xsel --clipboard
    else
        echo "Error: No clipboard utility available for this display session (pbcopy, wl-copy, xclip, or xsel)" >&2
        return 1
    fi
}

function cpbranch() {
    if git rev-parse --git-dir >/dev/null 2>&1; then
        git rev-parse --abbrev-ref HEAD | tr -d '\n' | _clipboard_copy
    else
        echo "not in a repo" >&2
        return 1
    fi
}

# fzf
# shellcheck source=/dev/null
[ -f ~/.fzf.bash ] && source ~/.fzf.bash
