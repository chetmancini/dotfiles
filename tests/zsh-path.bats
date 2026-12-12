#!/usr/bin/env bats
# tests/zsh-path.bats — shell PATH integration checks

setup() {
    load helpers.bash
    setup_temp_home
    # Do not inherit the developer's pnpm or XDG location into the fixture.
    unset PNPM_HOME XDG_DATA_HOME XDG_CACHE_HOME
}

teardown() {
    teardown_temp_home
}

assert_mise_preserves_pnpm_path() {
    local platform="$1" expected_home="$2"
    mkdir -p "$expected_home/bin"
    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        PATH="/usr/bin:/bin" \
        zsh -dfc '
        OSTYPE="$1"
        source "$DOTFILES_DIR/zsh/path.zsh"
        [[ "$PNPM_GLOBAL_BIN" == "$2/bin" ]] || exit 1
        mise() {
            [[ "$1" == activate ]] &&
                print -r -- "export PATH=/usr/bin:/bin"
        }
        source "$DOTFILES_DIR/zsh/tools/mise.zsh"
        [[ ":$PATH:" == *":$PNPM_HOME:"* ]] || exit 1
        [[ ":$PATH:" == *":$PNPM_GLOBAL_BIN:"* ]] || exit 1
        # The prompt/directory hook must recover both paths after later resets.
        export PATH=/usr/bin:/bin
        _dotfiles_restore_pnpm_path
        _dotfiles_restore_pnpm_path
        [[ ":$PATH:" == *":$PNPM_HOME:"* ]] || exit 1
        [[ ":$PATH:" == *":$PNPM_GLOBAL_BIN:"* ]]
    ' -- "$platform" "$expected_home"
    [ "$status" -eq 0 ]
}

@test "Mise activation preserves the macOS pnpm global bin" {
    assert_mise_preserves_pnpm_path darwin "$HOME/Library/pnpm"
}

@test "Mise activation preserves the Linux pnpm global bin" {
    assert_mise_preserves_pnpm_path linux-gnu "$HOME/.local/share/pnpm"
}

@test "Mise prefers the official ~/.local/bin install over PATH" {
    mkdir -p "$HOME/.local/bin"
    cat >"$HOME/.local/bin/mise" <<'EOF'
#!/bin/sh
[ "$1" = activate ] && printf '%s\n' 'export MISE_CORE_ACTIVATED=1'
EOF
    chmod +x "$HOME/.local/bin/mise"
    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        PATH="/usr/bin:/bin" \
        zsh -dfc '
        source "$DOTFILES_DIR/zsh/path.zsh"
        mise() {
            print -r -- "export MISE_PATH_ACTIVATED=1"
        }
        source "$DOTFILES_DIR/zsh/tools/mise.zsh"
        [[ "$MISE_CORE_ACTIVATED" == 1 ]] || exit 1
        [[ -z "${MISE_PATH_ACTIVATED:-}" ]]
    '
    [ "$status" -eq 0 ]
}

@test ".zshrc does not append mise activate (lives in zsh/tools/mise.zsh)" {
    run grep -n 'mise activate' "$DOTFILES_DIR/.zshrc"
    [ "$status" -ne 0 ]
}

@test "PATH puts personal bin and Homebrew ahead of /usr/local/bin" {
    local fake_brew="$HOME/fake-homebrew"
    local fake_usr_local="$HOME/fake-usr-local"
    mkdir -p "$fake_brew/bin" "$fake_usr_local/bin" "$HOME/bin"
    run env \
        DOTFILES_DIR="$DOTFILES_DIR" \
        HOME="$HOME" \
        HOMEBREW_PREFIX="$fake_brew" \
        PATH="/usr/bin:/bin" \
        zsh -dfc '
        source "$DOTFILES_DIR/zsh/path.zsh"
        # Verify ordering via array index lookup (1-based; 0 = missing)
        local idx_home=${path[(Ie)$HOME/bin]}
        local idx_personal=${path[(Ie)$DOTFILES_DIR/bin]}
        local idx_brew=${path[(Ie)$HOMEBREW_PREFIX/bin]}
        local idx_usr_local=${path[(Ie)/usr/local/bin]}
        (( idx_home > 0 && idx_personal > 0 && idx_brew > 0 )) || exit 1
        (( idx_home < idx_personal )) || exit 2
        (( idx_personal < idx_brew )) || exit 3
        if [[ -d /usr/local/bin ]]; then
            (( idx_usr_local > 0 && idx_brew < idx_usr_local )) || exit 4
        fi
    '
    [ "$status" -eq 0 ]
}

@test "editor selection sees nvim added by path setup and falls back to vi when absent" {
    mkdir -p "$HOME/bin"
    printf '#!/bin/sh\nexit 0\n' >"$HOME/bin/nvim"
    chmod +x "$HOME/bin/nvim"
    run env DOTFILES_DIR="$DOTFILES_DIR" PATH=/usr/bin:/bin zsh -dfc '
        PATH=""
        source "$DOTFILES_DIR/zsh/options.zsh"
        source "$DOTFILES_DIR/zsh/path.zsh"
        [[ "${commands[nvim]}" == "$HOME/bin/nvim" ]] || exit 1
        source "$DOTFILES_DIR/zsh/aliases.zsh"
        [[ "$EDITOR" == nvim && "${aliases[vi]}" == nvim ]]
    '
    [ "$status" -eq 0 ]

    run env DOTFILES_DIR="$DOTFILES_DIR" PATH=/usr/bin:/bin zsh -dfc '
        PATH=""
        source "$DOTFILES_DIR/zsh/aliases.zsh"
        [[ "$EDITOR" == vi && -z "${aliases[vi]:-}" ]]
    '
    [ "$status" -eq 0 ]
}
