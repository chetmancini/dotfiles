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

run_brewfile_parser() {
    run env HOME="$TMP_SYNC_ROOT" BREW_SYNC_SOURCE_ONLY=1 BREWFILE="$TMP_BREWFILE" bash -c '
        parser=$1
        set --
        source "$0"
        "$parser"
    ' "$DOTFILES_DIR/bin/brew-sync" "$1"
}

@test "get_brewfile_formulae strips tap prefix and comments" {
    cat >"$TMP_BREWFILE" <<'EOF'
brew "ripgrep"                  # fast grep
brew 'can1357/tap/omp', trusted: true
  brew "bat"                    # indented
# brew "ignored"
cask "font-hack"
EOF
    run_brewfile_parser get_brewfile_formulae
    [ "$status" -eq 0 ]
    [ "$output" = $'bat\nomp\nripgrep' ]
}

@test "get_brewfile_casks extracts casks only" {
    cat >"$TMP_BREWFILE" <<'EOF'
brew "ripgrep"
  cask 'ghostty' # indented
cask "font-hack-nerd-font"
# cask "ignored"
EOF
    run_brewfile_parser get_brewfile_casks
    [ "$status" -eq 0 ]
    [ "$output" = $'font-hack-nerd-font\nghostty' ]
}

@test "short_formula_names strips tap prefix" {
    run env HOME="$TMP_SYNC_ROOT" BREW_SYNC_SOURCE_ONLY=1 bash -c '
        source "$0"
        printf "%s\n" can1357/tap/omp ripgrep | short_formula_names
    ' "$DOTFILES_DIR/bin/brew-sync"
    [ "$status" -eq 0 ]
    [ "$output" = $'omp\nripgrep' ]
}

@test "brew-sync --add --dry-run previews a new formula without modifying the Brewfile" {
    printf 'brew "git"\n' >"$TMP_BREWFILE"
    cp "$TMP_BREWFILE" "$TMP_SYNC_ROOT/original"
    cat >"$TMP_SYNC_ROOT/brew" <<'BREW'
#!/bin/sh
if [ "$*" = 'list --formula' ]; then printf '%s\n' git wget; fi
BREW
    chmod +x "$TMP_SYNC_ROOT/brew"
    run env HOME="$TMP_SYNC_ROOT" BREWFILE="$TMP_BREWFILE" BREWFILE_OPTIONAL="$TMP_OPTIONAL" \
        BREWFILE_OPENCLAW="$TMP_OPTIONAL" PATH="$TMP_SYNC_ROOT:/usr/bin:/bin" \
        "$DOTFILES_DIR/bin/brew-sync" --add --dry-run
    [ "$status" -eq 0 ]
    [[ "$output" == *"[DRY RUN]"* ]]
    [[ "$output" == *"+ wget"* ]]
    cmp "$TMP_SYNC_ROOT/original" "$TMP_BREWFILE"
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

@test "brew-sync treats failed queries as errors, even with partial output" {
    printf 'brew "git"\n' >"$TMP_BREWFILE"
    cat >"$TMP_SYNC_ROOT/brew" <<'BREW'
#!/bin/sh
if [ "$*" = "$FAIL_QUERY" ]; then
    echo partial
    exit 42
fi
if [ "$*" = 'list --formula' ]; then echo git; fi
BREW
    chmod +x "$TMP_SYNC_ROOT/brew"
    for query in 'list --formula' 'list --cask' outdated; do
        run env HOME="$TMP_SYNC_ROOT" BREWFILE="$TMP_BREWFILE" FAIL_QUERY="$query" \
            PATH="$TMP_SYNC_ROOT:/usr/bin:/bin" "$DOTFILES_DIR/bin/brew-sync" --check
        [ "$status" -eq 2 ]
        [[ "$output" == *"Failed to query"* ]]
        [[ "$output" != *"up to date"* ]]
        [[ "$output" != *"is in sync"* ]]
    done
}

@test "brew-sync --update excludes optional installs but preserves shared core entries" {
    cat >"$TMP_SYNC_ROOT/core" <<'EOF'
tap "shared/tap"
brew "shared/tap/keep"
cask "keep-app"
EOF
    cat >"$TMP_SYNC_ROOT/optional" <<'EOF'
tap "shared/tap"
brew "shared/tap/keep"
brew "shared/tap/extra"
cask "keep-app"
cask "extra-app"
EOF
    printf 'brew "openclaw/tap/goplaces", trusted: true\n' >"$TMP_SYNC_ROOT/openclaw"
    cat >"$TMP_SYNC_ROOT/brew" <<'BREW'
#!/bin/sh
[ "$1 $2" = "bundle dump" ] || exit 42
cat >"${3#--file=}" <<'EOF'
tap "shared/tap"
brew "shared/tap/keep"
brew "shared/tap/extra"
brew "goplaces"
brew "wget"
cask "keep-app"
cask "extra-app"
EOF
BREW
    chmod +x "$TMP_SYNC_ROOT/brew"
    local core="$TMP_SYNC_ROOT/Brewfile"
    cp "$TMP_SYNC_ROOT/optional" "$TMP_OPTIONAL"
    cp "$TMP_SYNC_ROOT/openclaw" "$TMP_SYNC_ROOT/Brewfile.openclaw"
    for optional in "$TMP_OPTIONAL" "$TMP_SYNC_ROOT/missing"; do
        cp "$TMP_SYNC_ROOT/core" "$core"
        run env HOME="$TMP_SYNC_ROOT" BREWFILE="$core" BREWFILE_OPTIONAL="$optional" \
            BREWFILE_OPENCLAW="$TMP_SYNC_ROOT/Brewfile.openclaw" PATH="$TMP_SYNC_ROOT:/usr/bin:/bin" \
            "$DOTFILES_DIR/bin/brew-sync" --update <<<"y"
        [ "$status" -eq 0 ]
        grep -Fxq 'tap "shared/tap"' "$core"
        grep -Fxq 'brew "shared/tap/keep"' "$core"
        grep -Fxq 'cask "keep-app"' "$core"
        grep -Fxq 'brew "wget"' "$core"
        [[ "$(cat "$core")" != *goplaces* ]]
        if [ -f "$optional" ]; then
            [[ "$(cat "$core")" != *extra* ]]
        else
            grep -Fxq 'cask "extra-app"' "$core"
        fi
        cmp "$TMP_SYNC_ROOT/optional" "$TMP_OPTIONAL"
        cmp "$TMP_SYNC_ROOT/openclaw" "$TMP_SYNC_ROOT/Brewfile.openclaw"
        cmp "$TMP_SYNC_ROOT/core" "$core".backup.*
        rm "$core".backup.*
    done
}
