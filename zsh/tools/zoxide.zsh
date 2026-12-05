if command -v zoxide &> /dev/null; then
  (( $+functions[_dotfiles_cached_eval] )) || source "${${(%):-%N}:A:h}/cache.zsh"
  # --cmd cd makes zoxide own `cd` (it still cd's into literal paths) and adds
  # `cdi` for interactive fuzzy jumps. Replaces the hand-rolled cd() wrapper.
  _dotfiles_cached_eval zoxide zoxide zoxide init zsh --cmd cd
fi
