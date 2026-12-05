# Cache generated zsh init scripts under ${XDG_CACHE_HOME:-$HOME/.cache}/zsh/
# so shell startup avoids spawning `tool init zsh` on every launch.
# Regenerates when the cache is missing/empty, the binary is newer than the
# cache, its resolved realpath changed (Cellar/mise version bump), or the
# init invocation changed.
#
# Usage: _dotfiles_cached_eval <name> <bin> <cmd...>
_dotfiles_cached_eval() {
  local name="$1" bin="$2"
  shift 2

  local resolved="${bin:c}"
  # Shell functions (e.g. test stubs) have no binary on disk; eval directly.
  if [[ "$resolved" != /* || ! -f "$resolved" ]]; then
    eval "$("$@")"
    return $?
  fi

  local cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/zsh"
  local cache="${cache_dir}/${name}.zsh"
  local expected_header="# bin: ${resolved:A} | cmd: $*"
  local current_header=""

  if [[ -s "$cache" && ! "$resolved" -nt "$cache" ]]; then
    IFS= read -r current_header <"$cache"
    if [[ "$current_header" == "$expected_header" ]]; then
      source "$cache"
      return $?
    fi
  fi

  local output
  output="$("$@")" || return $?
  [[ -n "$output" ]] || return 0

  if [[ -d "$cache_dir" ]] || mkdir -p "$cache_dir" 2>/dev/null; then
    local tmp="${cache}.tmp.$$"
    if {
      print -r -- "$expected_header"
      print -r -- "$output"
    } >|"$tmp" 2>/dev/null && mv -f "$tmp" "$cache" 2>/dev/null; then
      source "$cache"
      return $?
    fi
    rm -f "$tmp" 2>/dev/null
  fi

  # Fallback if the cache directory is not writable.
  eval "$output"
}
