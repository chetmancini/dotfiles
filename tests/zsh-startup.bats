#!/usr/bin/env bats
# tests/zsh-startup.bats — startup caching, prompt expansion, and builtin checks

setup() {
    load helpers.bash
    setup_temp_home
    unset XDG_CACHE_HOME
}

teardown() {
    teardown_temp_home
}

@test "_dotfiles_cached_eval caches output and regenerates on binary mtime or path change" {
    mkdir -p "$HOME/bin"
    local tool="$HOME/bin/fake-tool"
    local count_file="$HOME/runs"
    cat >"$tool" <<EOF
#!/bin/sh
echo x >>"$count_file"
printf 'export FAKE_TOOL_VAL=%s\n' "\$1"
EOF
    chmod +x "$tool"

    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        PATH="$HOME/bin:/usr/bin:/bin" \
        zsh -dfc '
        source "$DOTFILES_DIR/zsh/tools/cache.zsh"
        _dotfiles_cached_eval fake-tool fake-tool fake-tool v1
        [[ "$FAKE_TOOL_VAL" == v1 ]] || exit 1
        [[ -s "$HOME/.cache/zsh/fake-tool.zsh" ]] || exit 2

        # Second call hits cache without re-running fake-tool
        unset FAKE_TOOL_VAL
        _dotfiles_cached_eval fake-tool fake-tool fake-tool v1
        [[ "$FAKE_TOOL_VAL" == v1 ]] || exit 3
        [[ "$(wc -l <"$HOME/runs" | tr -d " ")" == 1 ]] || exit 4

        # Newer binary invalidates cache
        touch -t 203001010000 "$HOME/bin/fake-tool"
        _dotfiles_cached_eval fake-tool fake-tool fake-tool v1
        [[ "$(wc -l <"$HOME/runs" | tr -d " ")" == 2 ]] || exit 5

        # Changed arguments invalidate cache
        _dotfiles_cached_eval fake-tool fake-tool fake-tool v2
        [[ "$FAKE_TOOL_VAL" == v2 ]] || exit 6
        [[ "$(wc -l <"$HOME/runs" | tr -d " ")" == 3 ]] || exit 7
    '
    [ "$status" -eq 0 ]
}

@test "chetmancini.zsh-theme uses parameter expansion with zero subshell forks" {
    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        PATH="/usr/bin:/bin" \
        zsh -dfc '
        autoload -Uz colors; colors
        setopt PROMPT_SUBST
        unset SSH_TTY SSH_CONNECTION DEVENV_WORKSPACE
        GIT_PROMPT_INFO=""
        source "$DOTFILES_DIR/chetmancini.zsh-theme"
        [[ "$PROMPT" != *"\$("* ]] || exit 1

        local plain=$(print -P -- "$PROMPT")
        [[ "$plain" != *"[alpha]"* ]] || exit 2

        DEVENV_WORKSPACE="alpha"
        GIT_PROMPT_INFO="git:(main)"
        local with_ctx=$(print -P -- "$PROMPT")
        [[ "$with_ctx" == *"[alpha]"* ]] || exit 3
        [[ "$with_ctx" == *"git:(main)"* ]] || exit 4

        SSH_TTY="/dev/pts/0"
        source "$DOTFILES_DIR/chetmancini.zsh-theme"
        [[ -n "$_SSH_INDICATOR" ]] || exit 5
    '
    [ "$status" -eq 0 ]
}

@test "zsh/aliases.zsh detects highest numeric postgresql@N version without forks" {
    mkdir -p "$HOME/brew/opt/postgresql@9" "$HOME/brew/opt/postgresql@10" "$HOME/brew/opt/postgresql@bad"
    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        HOMEBREW_PREFIX="$HOME/brew" \
        zsh -dfc '
        PATH=""
        source "$DOTFILES_DIR/zsh/aliases.zsh"
        [[ "$(alias start_postgres)" == *"brew services start postgresql@10"* ]] || exit 1
        [[ "$(alias stop_postgres)" == *"brew services stop postgresql@10"* ]] || exit 2
    '
    [ "$status" -eq 0 ]
}

@test "api_keys_1password.sh.template checks cache age without invoking find" {
    mkdir -p "$HOME/.cache/dotfiles"
    local cache="$HOME/.cache/dotfiles/op-secrets.zsh"
    printf 'export TEST_OP_SECRET=loaded\n' >"$cache"

    # Fresh cache: sources secret, emits no staleness warning, never needs PATH/find
    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        zsh -dfic '
        PATH=""
        source "$DOTFILES_DIR/api_keys_1password.sh.template"
        [[ "$TEST_OP_SECRET" == loaded ]] || exit 1
    '
    [ "$status" -eq 0 ]
    [[ "$output" != *"older than"* ]]

    # Stale cache: emits staleness warning even with empty PATH (no find binary)
    touch -t 202001010000 "$cache"
    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        zsh -dfic '
        PATH=""
        source "$DOTFILES_DIR/api_keys_1password.sh.template"
        [[ "$TEST_OP_SECRET" == loaded ]] || exit 1
    '
    [ "$status" -eq 0 ]
    [[ "$output" == *"older than 30d"* ]]
}

@test "_dotfiles_cached_eval resolves mise shims to the real tool binary" {
    local mise_data="$HOME/.local/share/mise"
    mkdir -p "$HOME/bin" "$mise_data/shims" "$mise_data/installs/tool/1.0" "$mise_data/installs/tool/2.0"

    cat >"$mise_data/installs/tool/1.0/tool" <<'EOF'
#!/bin/sh
printf 'export SHIM_TOOL_VER=1.0\n'
EOF
    cat >"$mise_data/installs/tool/2.0/tool" <<'EOF'
#!/bin/sh
printf 'export SHIM_TOOL_VER=2.0\n'
EOF
    chmod +x "$mise_data/installs/tool/1.0/tool" "$mise_data/installs/tool/2.0/tool"

    # Active version pointer that our fake mise reads
    printf '%s\n' "$mise_data/installs/tool/1.0/tool" >"$HOME/active-tool"
    cat >"$HOME/bin/mise" <<'EOF'
#!/bin/sh
if [ "$1" = "which" ] && [ "$2" = "tool" ]; then
    cat "$HOME/active-tool"
    exit 0
fi
exit 1
EOF
    chmod +x "$HOME/bin/mise"

    # Shim points at mise itself (matching real mise behavior)
    ln -s "$HOME/bin/mise" "$mise_data/shims/tool"

    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        MISE_DATA_DIR="$mise_data" \
        PATH="$mise_data/shims:$HOME/bin:/usr/bin:/bin" \
        zsh -dfc '
        source "$DOTFILES_DIR/zsh/tools/cache.zsh"
        tool() { "$(cat "$HOME/active-tool")"; }
        _dotfiles_cached_eval tool tool tool
        [[ "$SHIM_TOOL_VER" == "1.0" ]] || exit 1
        head -n 1 "$HOME/.cache/zsh/tool.zsh" | grep -q "installs/tool/1.0/tool" || exit 2

        # Upgrading tool under mise must invalidate the cache even though the shim did not change
        printf "%s\n" "$MISE_DATA_DIR/installs/tool/2.0/tool" >"$HOME/active-tool"
        unset SHIM_TOOL_VER
        _dotfiles_cached_eval tool tool tool
        [[ "$SHIM_TOOL_VER" == "2.0" ]] || exit 3
        head -n 1 "$HOME/.cache/zsh/tool.zsh" | grep -q "installs/tool/2.0/tool" || exit 4
    '
    [ "$status" -eq 0 ]
}

@test "zsh/tools/mise.zsh strips inherited mise shims and stale installs before activation" {
    local mise_data="$HOME/.local/share/mise"
    mkdir -p "$HOME/.local/bin" "$mise_data/shims" "$mise_data/installs/bat/old"
    cat >"$HOME/.local/bin/mise" <<'EOF'
#!/bin/sh
if [ "$1" = "activate" ]; then
    printf 'export ACTIVATED_PATH="$PATH"\n'
fi
EOF
    chmod +x "$HOME/.local/bin/mise"

    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        MISE_DATA_DIR="$mise_data" \
        __MISE_DIFF="stale" \
        PATH="$mise_data/shims:$mise_data/installs/bat/old:/usr/bin:/bin" \
        zsh -dfc '
        source "$DOTFILES_DIR/zsh/path.zsh"
        source "$DOTFILES_DIR/zsh/tools/mise.zsh"
        [[ ":$PATH:" != *":$MISE_DATA_DIR/shims:"* ]] || exit 1
        [[ ":$PATH:" != *":$MISE_DATA_DIR/installs/bat/old:"* ]] || exit 2
        [[ -z "${__MISE_DIFF:-}" ]] || exit 3
    '
    [ "$status" -eq 0 ]
}

@test "refresh-secrets round-trips escaped values and retains previous values on partial refresh" {
    run env DOTFILES_DIR="$DOTFILES_DIR" PATH=/usr/bin:/bin zsh -dfc '
        op() {
            [[ "$1" == whoami ]] && return 0
            [[ "$1" == read ]] || return 1
            case "$2" in
                op://first) print -r -- "$first" ;;
                op://second) print -r -- "$second"; return "$read_status" ;;
                *) return 1 ;;
            esac
        }
        source "$DOTFILES_DIR/api_keys_1password.sh.template"
        _dotfiles_op_entries=("TEST_FIRST|first" "TEST_SECOND|second")
        first=before
        second="spaces \\n \\t \$literal ; * \"quoted\""
        original="$second"
        read_status=0
        refresh-secrets || exit 1
        [[ "$TEST_FIRST" == before && "$TEST_SECOND" == "$original" ]] || exit 2
        zmodload zsh/stat
        zstat -A mode +mode "$_DOTFILES_OP_CACHE" || exit 3
        (( (mode[1] & 8#777) == 8#600 )) || exit 4

        first=after
        second=discard
        read_status=1
        unset TEST_FIRST TEST_SECOND
        refresh-secrets || exit 5
        [[ "$TEST_FIRST" == after && "$TEST_SECOND" == "$original" ]] || exit 6
        unset TEST_FIRST TEST_SECOND
        source "$_DOTFILES_OP_CACHE"
        [[ "$TEST_FIRST" == after && "$TEST_SECOND" == "$original" ]]
    '
    [ "$status" -eq 0 ]
    [[ "$output" == *"1/2 fetched"* ]]
    [[ "$output" != *"quoted"* ]]
}

@test "refresh-secrets leaves the previous cache intact after total read failure or a failed write" {
    mkdir -p "$HOME/.cache/dotfiles"
    local cache="$HOME/.cache/dotfiles/op-secrets.zsh"
    printf 'export TEST_FIRST=before\n' >"$cache"
    touch -t 202001010000 "$cache"
    run env DOTFILES_DIR="$DOTFILES_DIR" PATH=/usr/bin:/bin zsh -dfc '
        op() {
            [[ "$1" == whoami ]] && return 0
            [[ "$1" == read && "$failure" == write ]] || return 1
            print -r -- after
        }
        source "$DOTFILES_DIR/api_keys_1password.sh.template"
        _dotfiles_op_entries=("TEST_FIRST|first")
        zmodload zsh/stat
        zstat -A original +mtime "$_DOTFILES_OP_CACHE" || exit 1
        # Fail the cache write only, keeping the fake op output intact.
        print() {
            if [[ "$1" == -rl ]]; then
                touch "$HOME/write-attempted"
                return 1
            fi
            builtin print "$@"
        }
        for failure in read write; do
            refresh-secrets && exit 2
            [[ "$TEST_FIRST" == before ]] || exit 3
            [[ "$(<"$_DOTFILES_OP_CACHE")" == "export TEST_FIRST=before" ]] || exit 4
            zstat -A current +mtime "$_DOTFILES_OP_CACHE" || exit 5
            [[ "$current" == "$original" ]] || exit 6
            temps=("$HOME"/.cache/dotfiles/.op-secrets.*(N))
            (( ${#temps} == 0 )) || exit 7
        done
        [[ -f "$HOME/write-attempted" ]]
    '
    [ "$status" -eq 0 ]
    [[ "$output" == *"no values fetched"* ]]
    [[ "$output" != *"secrets refreshed"* ]]
}
