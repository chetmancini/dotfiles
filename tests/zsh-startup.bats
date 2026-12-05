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
