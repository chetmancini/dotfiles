#!/usr/bin/env bats

setup() {
    load helpers.bash
    setup_temp_home
    printf 'exit 42\n' >"$HOME/valid"
    printf 'if true; then\n' >"$HOME/broken"
}

teardown() {
    teardown_temp_home
}

check_syntax_target() {
    local target="$1" files="$2"
    # Fixture lists are explicit. Avoid invoking a mise shim in a temporary HOME.
    local command=(make -C "$DOTFILES_DIR" SHFMT=true "$target")

    run "${command[@]}" "$files=$HOME/valid $HOME/valid"
    [ "$status" -eq 0 ]

    run "${command[@]}" "$files=$HOME/broken $HOME/valid"
    [ "$status" -ne 0 ]
    [[ "$output" == *"$HOME/broken"* ]]

    run "${command[@]}" "$files=$HOME/valid $HOME/broken $HOME/valid"
    [ "$status" -ne 0 ]
    [[ "$output" == *"$HOME/broken"* ]]
}

@test "shell-syntax rejects a broken Bash script anywhere in the list" {
    check_syntax_target shell-syntax BASH_SYNTAX_FILES
}

@test "zsh-check parses each module and propagates failures" {
    check_syntax_target zsh-check ZSH_FILES
}
