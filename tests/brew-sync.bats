#!/usr/bin/env bats
# tests/brew-sync.bats — parsing and help for brew-sync
# No real brew needed; parsing tests use temp Brewfiles.

setup() {
    load helpers.bash
    DOTFILES_DIR="$(cd "$BATS_TEST_DIRNAME/.." && pwd)"
    TMP_BREWFILE="$(mktemp "${TMPDIR:-/tmp}/Brewfile.XXXXXX")"
    TMP_OPTIONAL="$(mktemp "${TMPDIR:-/tmp}/Brewfile.optional.XXXXXX")"
    TMP_SYNC_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/brew-sync.XXXXXX")"
}

teardown() {
    rm -f "$TMP_BREWFILE" "$TMP_OPTIONAL"
    rm -rf "$TMP_SYNC_ROOT"
}

@test "brew-sync --help prints usage" {
    run "$DOTFILES_DIR/bin/brew-sync" --help
    [ "$status" -eq 0 ]
    [[ "$output" == *"Usage: brew-sync"* ]]
    [[ "$output" == *"--add"* ]]
}

@test "OpenClaw packages stay out of core drift and add even without optional Brewfile" {
    printf 'brew "ripgrep"\n' >"$TMP_BREWFILE"
    mkdir -p "$TMP_SYNC_ROOT/bin" "$TMP_SYNC_ROOT/home"
    cat >"$TMP_SYNC_ROOT/bin/brew" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = list ] && [ "$2" = --formula ]; then
    printf '%s\n' ripgrep gifgrep goplaces imsg
    [ -z "${EXTRA_FORMULA:-}" ] || printf '%s\n' "$EXTRA_FORMULA"
fi
exit 0
EOF
    chmod +x "$TMP_SYNC_ROOT/bin/brew"

    for optional in "$TMP_OPTIONAL" "$TMP_SYNC_ROOT/missing"; do
        run env HOME="$TMP_SYNC_ROOT/home" \
            BREWFILE="$TMP_BREWFILE" BREWFILE_OPTIONAL="$optional" \
            PATH="$TMP_SYNC_ROOT/bin:$PATH" "$DOTFILES_DIR/bin/brew-sync" --check
        [ "$status" -eq 0 ]
        [[ "$output" == *"Brewfile.openclaw"* ]]
    done

    run env HOME="$TMP_SYNC_ROOT/home" \
        BREWFILE="$TMP_BREWFILE" BREWFILE_OPTIONAL="$TMP_SYNC_ROOT/missing" \
        EXTRA_FORMULA=wget PATH="$TMP_SYNC_ROOT/bin:$PATH" \
        "$DOTFILES_DIR/bin/brew-sync" --add
    [ "$status" -eq 0 ]
    grep -qx 'brew "wget"' "$TMP_BREWFILE"
    [ "$(wc -l <"$TMP_BREWFILE" | tr -d ' ')" = 2 ]
}

@test "get_brewfile_formulae strips tap prefix and comments" {
    cat >"$TMP_BREWFILE" <<'EOF'
brew "ripgrep"                  # fast grep
brew "can1357/tap/omp"          # tap-prefixed
  brew "bat"                    # indented
# brew "ignored"
cask "font-hack"
EOF
    # Source parsing helpers by extracting functions from brew-sync
    # Replicate get_brewfile_formulae logic directly for isolation
    run bash -c "
        BREWFILE='$TMP_BREWFILE'
        get_brewfile_formulae() {
            grep -E '^[[:space:]]*brew[[:space:]]+\"' \"\$BREWFILE\" 2>/dev/null |
                sed -E 's/^[[:space:]]*brew[[:space:]]+\"([^\"]+)\".*/\1/' |
                sed -E 's|^.*/||' |
                sort -u
        }
        get_brewfile_formulae
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"bat"* ]]
    [[ "$output" == *"omp"* ]]
    [[ "$output" == *"ripgrep"* ]]
    # Should NOT include cask or commented lines
    [[ "$output" != *"font-hack"* ]]
    [[ "$output" != *"ignored"* ]]
}

@test "get_brewfile_casks extracts casks only" {
    cat >"$TMP_BREWFILE" <<'EOF'
brew "ripgrep"
cask "ghostty"
  cask "font-hack-nerd-font"  # nerd font
# cask "ignored"
EOF
    run bash -c "
        BREWFILE='$TMP_BREWFILE'
        get_brewfile_casks() {
            grep -E '^[[:space:]]*cask[[:space:]]+\"' \"\$BREWFILE\" 2>/dev/null |
                sed -E 's/^[[:space:]]*cask[[:space:]]+\"([^\"]+)\".*/\1/' |
                sort -u
        }
        get_brewfile_casks
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"ghostty"* ]]
    [[ "$output" == *"font-hack-nerd-font"* ]]
    [[ "$output" != *"ripgrep"* ]]
}

@test "short_formula_names strips tap prefix" {
    run bash -c "
        source <(grep -A2 '^short_formula_names()' '$DOTFILES_DIR/bin/brew-sync')
        printf 'can1357/tap/omp\nripgrep\n' | short_formula_names
    "
    [ "$status" -eq 0 ]
    [[ "$output" == *"omp"* ]]
    [[ "$output" == *"ripgrep"* ]]
}

@test "brew-sync --dry-run does not modify Brewfile" {
    cat >"$TMP_BREWFILE" <<'EOF'
brew "ripgrep"
EOF
    # Run with BREWFILE override; --check should not fail due to missing brew
    # We stub brew via PATH to avoid requiring Homebrew
    fake_bin="$(mktemp -d "${TMPDIR:-/tmp}/fakebin.XXXXXX")"
    cat >"$fake_bin/brew" <<'EOS'
#!/usr/bin/env bash
if [[ "$1" == "list" ]]; then exit 0; fi
if [[ "$1" == "outdated" ]]; then exit 0; fi
if [[ "$1" == "autoremove" ]]; then exit 0; fi
exit 0
EOS
    chmod +x "$fake_bin/brew"
    run env BREWFILE="$TMP_BREWFILE" PATH="$fake_bin:$PATH" "$DOTFILES_DIR/bin/brew-sync" --check
    # Should exit 0 when in sync (empty vs empty) or 1 if drift — either is valid
    # but Brewfile must not be modified
    [[ "$(cat "$TMP_BREWFILE")" == 'brew "ripgrep"'* ]]
    rm -rf "$fake_bin"
}

@test "brew-sync accepts a policy-managed cask outside Homebrew" {
    cat >"$TMP_BREWFILE" <<'EOF'
cask "claude-code"
EOF
    fake_bin="$(mktemp -d "${TMPDIR:-/tmp}/fakebin.XXXXXX")"
    cat >"$fake_bin/brew" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = "list" ] || [ "$1" = "outdated" ] || [ "$1" = "autoremove" ]; then
    exit 0
fi
exit 1
EOF
    cat >"$fake_bin/claude" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
    chmod +x "$fake_bin/brew" "$fake_bin/claude"

    run env \
        BREWFILE="$TMP_BREWFILE" \
        PATH="$fake_bin:$PATH" \
        "$DOTFILES_DIR/bin/brew-sync" --check
    [ "$status" -eq 0 ]
    [[ "$output" == *"claude-code: vendor via claude"* ]]
    rm -rf "$fake_bin"
}

@test "brew-sync accepts official mise outside Homebrew" {
    cat >"$TMP_BREWFILE" <<'EOF'
brew "mise"
EOF
    fake_bin="$(mktemp -d "${TMPDIR:-/tmp}/fakebin.XXXXXX")"
    cat >"$fake_bin/brew" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = "list" ] || [ "$1" = "outdated" ] || [ "$1" = "autoremove" ]; then
    exit 0
fi
exit 1
EOF
    cat >"$fake_bin/mise" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
    chmod +x "$fake_bin/brew" "$fake_bin/mise"

    run env \
        BREWFILE="$TMP_BREWFILE" \
        PATH="$fake_bin:$PATH" \
        "$DOTFILES_DIR/bin/brew-sync" --check
    [ "$status" -eq 0 ]
    [[ "$output" == *"mise: vendor via mise"* ]]
    rm -rf "$fake_bin"
}

@test "brew-sync add does not restore a migrated CLI declaration" {
    printf 'brew "git"\n' >"$TMP_BREWFILE"
    cat >"$TMP_SYNC_ROOT/brew" <<'BREW'
#!/usr/bin/env bash
if [ "$1" = list ] && [ "$2" = --formula ]; then
    printf '%s\n' git git-delta
fi
BREW
    printf '#!/bin/sh\nexit 0\n' >"$TMP_SYNC_ROOT/delta"
    chmod +x "$TMP_SYNC_ROOT/brew" "$TMP_SYNC_ROOT/delta"

    run env HOME="$TMP_SYNC_ROOT" BREWFILE="$TMP_BREWFILE" \
        BREWFILE_OPTIONAL="$TMP_OPTIONAL" PATH="$TMP_SYNC_ROOT:/usr/bin:/bin" \
        "$DOTFILES_DIR/bin/brew-sync" --add

    [ "$status" -eq 0 ]
    [ "$(cat "$TMP_BREWFILE")" = 'brew "git"' ]
    [[ "$output" == *"git-delta: mise via delta"* ]]
}

write_brew_stub() {
    local bin="$1"
    cat >"$bin/brew" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = list ] && [ "$2" = --formula ]; then
    printf '%s\n' git
    exit 0
fi
if [ "$1" = list ] && [ "$2" = --cask ]; then
    exit 0
fi
if [ "$1" = outdated ]; then
    printf '%s\n' git
    exit 0
fi
if [ "$1" = autoremove ]; then
    exit 0
fi
exit 0
EOF
    chmod +x "$bin/brew"
}

@test "brew-sync --check returns 3 when the only issue is outdated packages" {
    printf 'brew "git"\n' >"$TMP_BREWFILE"
    : >"$TMP_OPTIONAL"
    local fake_bin="$TMP_SYNC_ROOT/bin"
    mkdir -p "$fake_bin"
    write_brew_stub "$fake_bin"

    run env BREWFILE="$TMP_BREWFILE" BREWFILE_OPTIONAL="$TMP_OPTIONAL" \
        BREWFILE_OPENCLAW="$TMP_OPTIONAL" PATH="$fake_bin:/usr/bin:/bin" \
        "$DOTFILES_DIR/bin/brew-sync" --check

    [ "$status" -eq 3 ]
    [[ "$output" == *"brew upgrade"* ]]
    [[ "$output" != *"brew-sync --add"* ]]
}

@test "brew-sync --check keeps drift ahead of outdated packages" {
    printf 'brew "git"\n' >"$TMP_BREWFILE"
    : >"$TMP_OPTIONAL"
    local fake_bin="$TMP_SYNC_ROOT/bin"
    mkdir -p "$fake_bin"
    cat >"$fake_bin/brew" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = list ] && [ "$2" = --formula ]; then
    printf '%s\n' git wget
    exit 0
fi
if [ "$1" = outdated ]; then
    printf '%s\n' git
    exit 0
fi
exit 0
EOF
    chmod +x "$fake_bin/brew"

    run env BREWFILE="$TMP_BREWFILE" BREWFILE_OPTIONAL="$TMP_OPTIONAL" \
        BREWFILE_OPENCLAW="$TMP_OPTIONAL" PATH="$fake_bin:/usr/bin:/bin" \
        "$DOTFILES_DIR/bin/brew-sync" --check

    [ "$status" -eq 1 ]
    [[ "$output" == *"wget"* ]]
    [[ "$output" == *"brew upgrade"* ]]
}

@test "brew-sync ignores installed dependency-only formulae" {
    printf 'brew "git"\n' >"$TMP_BREWFILE"
    : >"$TMP_OPTIONAL"
    local fake_bin="$TMP_SYNC_ROOT/bin"
    mkdir -p "$fake_bin"
    cat >"$fake_bin/brew" <<'EOF'
#!/usr/bin/env bash
if [ "$1" = list ] && [ "$2" = --formula ]; then
    printf '%s\n' brotli git
    exit 0
fi
exit 0
EOF
    chmod +x "$fake_bin/brew"

    run env BREWFILE="$TMP_BREWFILE" BREWFILE_OPTIONAL="$TMP_OPTIONAL" \
        BREWFILE_OPENCLAW="$TMP_OPTIONAL" PATH="$fake_bin:/usr/bin:/bin" \
        "$DOTFILES_DIR/bin/brew-sync" --check
    [ "$status" -eq 0 ]
    [[ "$output" != *"installed but not in Brewfile"* ]]

    run env BREWFILE="$TMP_BREWFILE" BREWFILE_OPTIONAL="$TMP_OPTIONAL" \
        BREWFILE_OPENCLAW="$TMP_OPTIONAL" PATH="$fake_bin:/usr/bin:/bin" \
        "$DOTFILES_DIR/bin/brew-sync" --add
    [ "$status" -eq 0 ]
    [ "$(cat "$TMP_BREWFILE")" = 'brew "git"' ]
    [[ "$output" == *"Nothing to add"* ]]
}

@test "dependency-only formulae stay out of a regenerated Brewfile" {
    cat >"$TMP_BREWFILE" <<'EOF'
brew "git"
brew "brotli"
brew "homebrew/core/xz"
brew "docker-completion"
brew "curl"
cask "ghostty"
EOF
    run bash -c '
        export BREW_SYNC_SOURCE_ONLY=1
        export BREWFILE="$1"
        export BREWFILE_OPTIONAL="$2"
        export BREWFILE_OPENCLAW="$2"
        script=$3
        set --
        # shellcheck disable=SC1090
        source "$script"
        prune_dependency_only_entries
    ' bash "$TMP_BREWFILE" "$TMP_OPTIONAL" "$DOTFILES_DIR/bin/brew-sync"

    [ "$status" -eq 0 ]
    brewfile=$(cat "$TMP_BREWFILE")
    [[ "$brewfile" == *'brew "git"'* ]]
    [[ "$brewfile" == *'brew "curl"'* ]]
    [[ "$brewfile" == *'cask "ghostty"'* ]]
    [[ "$brewfile" != *brotli* ]]
    [[ "$brewfile" != *xz* ]]
    [[ "$brewfile" != *docker-completion* ]]
}
