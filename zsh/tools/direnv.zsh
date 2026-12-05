# direnv — load project .envrc when cd'ing into a directory.
# Per project: create .envrc, then `direnv allow`. Never commit secrets;
# prefer gitignored .env + `dotenv`/`source_env`, or `op inject`.
if command -v direnv &>/dev/null; then
  (( $+functions[_dotfiles_cached_eval] )) || source "${${(%):-%N}:A:h}/cache.zsh"
  _dotfiles_cached_eval direnv direnv direnv hook zsh
fi
