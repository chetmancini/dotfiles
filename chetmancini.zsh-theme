# Precompute session-constant SSH indicator and devenv wrapper tokens so
# PROMPT redraws use pure parameter expansion with zero subshell forks.
if [[ -n "${SSH_TTY:-}" || -n "${SSH_CONNECTION:-}" ]]; then
  _SSH_INDICATOR="%{$fg_bold[yellow]%}%m%{$reset_color%} "
else
  _SSH_INDICATOR=""
fi

_DEVENV_PREFIX="%{$fg_bold[blue]%}["
_DEVENV_SUFFIX="]%{$reset_color%} "

PROMPT='%{$fg_bold[red]%}λ ${_SSH_INDICATOR}${DEVENV_WORKSPACE:+${_DEVENV_PREFIX}${DEVENV_WORKSPACE}${_DEVENV_SUFFIX}}%{$fg_bold[green]%}%p %{$fg[cyan]%}%c %{$fg_bold[blue]%}${GIT_PROMPT_INFO}%{$fg_bold[blue]%} % %{$reset_color%}'
