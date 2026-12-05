# Version managers — mise is the single runtime manager (node, python, …).
# mise owns uv/pnpm/bun executables; those tools manage project packages.
# Official/core install lives at ~/.local/bin (not Homebrew).
# Equivalent to: eval "$(~/.local/bin/mise activate zsh)"
_dotfiles_mise="${HOME}/.local/bin/mise"
if [[ ! -x "$_dotfiles_mise" ]]; then
  _dotfiles_mise="${${:-mise}:c}"
  if [[ "$_dotfiles_mise" != /* || ! -x "$_dotfiles_mise" ]]; then
    _dotfiles_mise="$(command -v mise 2>/dev/null || true)"
  fi
fi
if [[ -n "$_dotfiles_mise" ]]; then
  # Interactive shells activate mise directly (putting real tool install dirs on
  # PATH). Strip inherited mise shims and stale install dirs before activation
  # so shims never shadow direct binaries or freeze _dotfiles_cached_eval onto
  # the mise executable itself.
  _dotfiles_mise_data="${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}"
  path=(${path:#$_dotfiles_mise_data/shims})
  path=(${path:#$_dotfiles_mise_data/installs/*})
  export PATH
  unset _dotfiles_mise_data __MISE_DIFF __MISE_SESSION __MISE_ORIG_PATH

  if [[ "$_dotfiles_mise" == /* && -f "$_dotfiles_mise" ]]; then
    (( $+functions[_dotfiles_cached_eval] )) || source "${${(%):-%N}:A:h}/cache.zsh"
    _dotfiles_mise_generate() {
      local raw line
      raw="$(env -u MISE_SHELL -u __MISE_DIFF -u __MISE_SESSION -u __MISE_ORIG_PATH PATH="${HOME}/.local/bin:/usr/bin:/bin" "$_dotfiles_mise" activate zsh)" || return $?
      # Drop snapshot PATH/__MISE_ORIG_PATH lines tied to the generation env;
      # mise's own __MISE_ORIG_PATH guard and _mise_hook --force populate them
      # dynamically from each shell's real PATH.
      for line in "${(@f)raw}"; do
        [[ "$line" == "export __MISE_ORIG_PATH='"* || "$line" == "export PATH='"* ]] && continue
        print -r -- "$line"
      done
    }
    _dotfiles_cached_eval mise "$_dotfiles_mise" _dotfiles_mise_generate
    unfunction _dotfiles_mise_generate
  else
    eval "$("$_dotfiles_mise" activate zsh)"
  fi

  # Mise rebuilds PATH and can drop pnpm's home and global bin directories.
  # Register these after activate so they run after mise's own hooks.
  _dotfiles_restore_pnpm_path() {
    path_add "$PNPM_HOME" "$PNPM_GLOBAL_BIN"
    export PATH
  }

  autoload -Uz add-zsh-hook
  add-zsh-hook -d precmd _dotfiles_restore_pnpm_path 2>/dev/null || :
  add-zsh-hook -d chpwd _dotfiles_restore_pnpm_path 2>/dev/null || :
  add-zsh-hook precmd _dotfiles_restore_pnpm_path
  add-zsh-hook chpwd _dotfiles_restore_pnpm_path
  _dotfiles_restore_pnpm_path
fi
unset _dotfiles_mise
