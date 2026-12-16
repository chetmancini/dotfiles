#!/usr/bin/env bats

setup() {
    load helpers.bash
    TEST_ROOT="$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-profiles.XXXXXX")"
    export HOME="$TEST_ROOT/home"
    mkdir -p "$HOME" "$TEST_ROOT/bin"
    export PATH="$TEST_ROOT/bin:$PATH"
    export PACKAGE_LOG="$TEST_ROOT/packages"
    export MISE_PACKAGE_LOG="$TEST_ROOT/mise-packages"
}

teardown() {
    rm -rf "$TEST_ROOT"
}

platform() {
    printf '#!/bin/sh\nif [ "$1" = -m ]; then echo %s; else echo %s; fi\n' "${2:-arm64}" "$1" >"$TEST_ROOT/bin/uname"
    chmod +x "$TEST_ROOT/bin/uname"
}

stub_mise() {
    cat >"$TEST_ROOT/bin/mise" <<'MISE'
#!/bin/sh
[ -L "$HOME/.config/mise" ] || exit 41
# Compare resolved paths because TMPDIR may have a trailing slash on macOS.
home_real=$(cd "$HOME" && pwd -P) || exit 42
pwd_real=$(pwd -P) || exit 42
[ "$pwd_real" = "$home_real" ] || exit 42
printf '%s\n' "$*" >"$MISE_PACKAGE_LOG"
MISE
    chmod +x "$TEST_ROOT/bin/mise"
}

install_profile() {
    run "$DOTFILES_DIR/install.sh" --yes --skip-packages --skip-tpm --skip-api-keys --skip-hooks --no-clear "$@"
    [ "$status" -eq 0 ]
}

@test "each profile installs only its links and passes doctor on both platforms" {
    for os in Linux Darwin; do
        platform "$os"
        for profile in minimal development desktop; do
            export HOME="$TEST_ROOT/$os-$profile"
            mkdir -p "$HOME"
            install_profile --profile "$profile"
            [ -L "$HOME/.zshrc" ]
            [ "$(cat "$HOME/.config/dotfiles/profile")" = "$profile" ]
            if [ "$profile" = minimal ]; then
                [ ! -e "$HOME/.config/nvim" ]
                [ ! -e "$HOME/.npm-global" ]
            else
                [ -L "$HOME/.config/nvim" ]
                [ -f "$HOME/.npmrc" ]
                [ ! -L "$HOME/.npmrc" ]
                cmp "$DOTFILES_DIR/npm/npmrc" "$HOME/.npmrc"
            fi
            if [ "$profile" = desktop ]; then
                [ -L "$HOME/.config/ghostty" ]
            else
                [ ! -e "$HOME/.config/ghostty" ]
            fi
            if [ "$os" = Linux ]; then
                [ ! -e "$HOME/.bashrc" ]
            else
                [ -L "$HOME/.bashrc" ]
            fi
            run "$DOTFILES_DIR/bin/doctor" --skip-tools
            [ "$status" -eq 0 ]
        done
    done
}

@test "machine-local config absorbs writes across reinstalls without changing another HOME" {
    platform Darwin
    local overrides="$HOME/.config/dotfiles/local" file
    mkdir -p "$overrides/uv"
    for file in .bash_profile .bashrc .zshrc .gitconfig; do
        printf '# local\n' >"$overrides/$file"
    done
    cp "$DOTFILES_DIR/uv/uv.toml" "$overrides/uv/"
    install_profile --profile development
    for file in .bash_profile .bashrc .zshrc .gitconfig; do
        [ "$HOME/$file" -ef "$overrides/$file" ]
    done
    [ "$HOME/.config/uv" -ef "$overrides/uv" ]
    [ "$HOME/.gitignore" -ef "$DOTFILES_DIR/.gitignore" ]
    printf '# managed setting\n' >>"$HOME/.zshrc"
    install_profile --profile development
    grep -q 'managed setting' "$overrides/.zshrc"
    run "$DOTFILES_DIR/bin/doctor" --skip-tools
    [ "$status" -eq 0 ]

    export HOME="$TEST_ROOT/personal"
    mkdir -p "$HOME"
    install_profile --profile development
    for file in .bash_profile .bashrc .zshrc .gitconfig; do
        [ "$HOME/$file" -ef "$DOTFILES_DIR/$file" ]
    done
    [ "$HOME/.config/uv" -ef "$DOTFILES_DIR/uv" ]
}

@test "npm config migration detaches old links and preserves local settings on reinstall" {
    platform Darwin
    ln -s "$DOTFILES_DIR/npm/npmrc" "$HOME/.npmrc"
    install_profile --profile development --plan
    [ -L "$HOME/.npmrc" ]
    install_profile --profile development
    [ ! -L "$HOME/.npmrc" ]
    cmp "$DOTFILES_DIR/npm/npmrc" "$HOME/.npmrc"
    printf '\n@private-test:registry=https://registry.example.invalid\n' >>"$HOME/.npmrc"
    cp "$HOME/.npmrc" "$TEST_ROOT/expected-npmrc"
    install_profile --profile development
    cmp "$TEST_ROOT/expected-npmrc" "$HOME/.npmrc"
    run grep -q '@private-test' "$DOTFILES_DIR/npm/npmrc"
    [ "$status" -eq 1 ]
}

@test "install preserves a preexisting local npm config" {
    platform Linux
    printf '@private-test:registry=https://registry.example.invalid\n' >"$HOME/.npmrc"
    cp "$HOME/.npmrc" "$TEST_ROOT/expected-npmrc"
    install_profile --profile development
    [ ! -L "$HOME/.npmrc" ]
    cmp "$TEST_ROOT/expected-npmrc" "$HOME/.npmrc"
}

@test "removed root npm config links migrate without switching global stores" {
    platform Darwin
    ln -s "$DOTFILES_DIR" "$HOME/dotfiles"
    ln -s dotfiles/.npmrc "$HOME/.npmrc"
    [ ! -e "$HOME/.npmrc" ]
    install_profile --profile development --plan
    [ -L "$HOME/.npmrc" ]
    install_profile --profile development
    [ -f "$HOME/.npmrc" ]
    [ ! -L "$HOME/.npmrc" ]
    sed '/^prefix=/d' "$DOTFILES_DIR/npm/npmrc" >"$TEST_ROOT/expected-npmrc"
    cmp "$TEST_ROOT/expected-npmrc" "$HOME/.npmrc"
}

@test "install preserves an unrelated dangling npm config link" {
    platform Darwin
    ln -s "$TEST_ROOT/.npmrc" "$HOME/.npmrc"
    install_profile --profile development
    [ "$(readlink "$HOME/.npmrc")" = "$TEST_ROOT/.npmrc" ]
}

@test "Linux defaults preserve Omarchy Bash and terminal configuration" {
    platform Linux
    mkdir -p "$HOME/.config/ghostty"
    echo omarchy >"$HOME/.bashrc"
    echo theme >"$HOME/.config/ghostty/config"
    install_profile
    [ "$(cat "$HOME/.bashrc")" = omarchy ]
    [ "$(cat "$HOME/.config/ghostty/config")" = theme ]
    [ "$(cat "$HOME/.config/dotfiles/profile")" = development ]
}

@test "plan and invalid profile leave home untouched" {
    platform Linux
    install_profile --profile minimal --plan
    [ -z "$(ls -A "$HOME")" ]
    run "$DOTFILES_DIR/install.sh" --profile bogus --yes
    [ "$status" -ne 0 ]
    [ -z "$(ls -A "$HOME")" ]
}

@test "Arch installs native packages and mise tools in separate steps" {
    platform Linux
    stub_mise
    printf '#!/bin/sh\nexit 0\n' >"$TEST_ROOT/bin/pacman"
    printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "$PACKAGE_LOG"\n' >"$TEST_ROOT/bin/sudo"
    chmod +x "$TEST_ROOT/bin/pacman" "$TEST_ROOT/bin/sudo"
    run "$DOTFILES_DIR/install.sh" --profile development --plan --yes --skip-tpm --skip-api-keys --skip-hooks --no-clear
    [ "$status" -eq 0 ]
    [[ "$output" == *"sudo pacman -S --needed"* ]]
    [[ "$output" == *"Would run: mise install (global config:"* ]]
    [ ! -e "$PACKAGE_LOG" ]
    [ ! -e "$MISE_PACKAGE_LOG" ]
    run "$DOTFILES_DIR/install.sh" --profile development --yes --skip-tpm --skip-api-keys --skip-hooks --no-clear
    [ "$status" -eq 0 ]
    grep -qx git "$PACKAGE_LOG"
    grep -qx neovim "$PACKAGE_LOG"
    grep -qx wl-clipboard "$PACKAGE_LOG"
    [ "$(cat "$MISE_PACKAGE_LOG")" = install ]
    run grep -Ex 'atuin|direnv|eza|git-delta|yazi' "$PACKAGE_LOG"
    [ "$status" -eq 1 ]
    run grep -qx ghostty "$PACKAGE_LOG"
    [ "$status" -eq 1 ]
    run grep -qx -- -Sy "$PACKAGE_LOG"
    [ "$status" -eq 1 ]
}

@test "Mac development excludes all desktop casks from Homebrew" {
    platform Darwin
    stub_mise
    cat >"$TEST_ROOT/bin/brew" <<'BREW'
#!/bin/sh
if [ "$1" = bundle ]; then
    printf '%s\n' "$HOMEBREW_BUNDLE_CASK_SKIP" > "$PACKAGE_LOG"
fi
BREW
    chmod +x "$TEST_ROOT/bin/brew"
    run "$DOTFILES_DIR/install.sh" --profile development --yes --skip-tpm --skip-api-keys --skip-hooks --no-clear
    [ "$status" -eq 0 ]
    grep -q ghostty "$PACKAGE_LOG"
    grep -q font-hack "$PACKAGE_LOG"
    [ "$(cat "$MISE_PACKAGE_LOG")" = install ]
}

@test "minimal installs gh and delta through mise on macOS and Linux" {
    stub_mise
    for tool in brew pacman sudo gh delta tmux; do
        printf '#!/bin/sh\nexit 0\n' >"$TEST_ROOT/bin/$tool"
        chmod +x "$TEST_ROOT/bin/$tool"
    done
    for host in Darwin:arm64 Darwin:x86_64 Linux:x86_64; do
        platform "${host%:*}" "${host#*:}"
        export HOME="$TEST_ROOT/minimal-${host/:/-}"
        mkdir -p "$HOME"
        run "$DOTFILES_DIR/install.sh" --profile minimal --yes --skip-tpm --skip-hooks --no-clear
        [ "$status" -eq 0 ]
        if [ "$host" = Darwin:x86_64 ]; then
            [ "$(cat "$MISE_PACKAGE_LOG")" = 'install gh rust cargo:git-delta' ]
        else
            [ "$(cat "$MISE_PACKAGE_LOG")" = 'install gh delta' ]
        fi
        run "$DOTFILES_DIR/bin/doctor" --strict
        [ "$status" -eq 0 ]
        [[ "$output" == *"Command available: gh"* ]]
        [[ "$output" == *"Command available: delta"* ]]
        [[ "$output" != *"cargo:git-delta"* ]]
        [[ "$output" != *"Command available: rust"* ]]
        rm "$MISE_PACKAGE_LOG"
    done
}

@test "Linux rejects optional Mac packages before installing anything" {
    platform Linux
    run "$DOTFILES_DIR/install.sh" --yes --with-optional-brew
    [ "$status" -ne 0 ]
    [ -z "$(ls -A "$HOME")" ]
}

@test "Linux pnpm paths preserve custom settings and use XDG defaults" {
    run env DOTFILES_DIR="$DOTFILES_DIR" zsh -fc '
        OSTYPE=linux-gnu
        unset PNPM_HOME JAVA_HOME
        export XDG_DATA_HOME="$HOME/data"
        mkdir -p "$XDG_DATA_HOME/pnpm"
        source "$DOTFILES_DIR/zsh/path.zsh"
        [[ "$PNPM_HOME" = "$HOME/data/pnpm" ]] || exit 1
        [[ ":$PATH:" = *":$PNPM_HOME:"* ]] || exit 1
        export PNPM_HOME="$HOME/custom"
        source "$DOTFILES_DIR/zsh/path.zsh"
        [[ "$PNPM_HOME" = "$HOME/custom" ]]
    '
    [ "$status" -eq 0 ]
}

@test "reinstall retains the saved minimal profile on both platforms" {
    for os in Linux Darwin; do
        platform "$os"
        export HOME="$TEST_ROOT/reinstall-$os"
        mkdir -p "$HOME"
        install_profile --profile minimal
        install_profile
        [ "$(cat "$HOME/.config/dotfiles/profile")" = minimal ]
        [ ! -e "$HOME/.config/nvim" ]
        [ ! -e "$HOME/.config/ghostty" ]
    done
}

@test "explicit profile overrides saved state while preview preserves it" {
    platform Linux
    install_profile --profile minimal
    install_profile --profile development --plan
    [[ "$output" == *"profile: development"* ]]
    [ "$(cat "$HOME/.config/dotfiles/profile")" = minimal ]
    [ ! -e "$HOME/.config/nvim" ]
    install_profile --profile development
    [ "$(cat "$HOME/.config/dotfiles/profile")" = development ]
    [ -L "$HOME/.config/nvim" ]
}

@test "saved profile without a trailing newline is accepted" {
    platform Linux
    mkdir -p "$HOME/.config/dotfiles"
    printf minimal >"$HOME/.config/dotfiles/profile"
    install_profile --plan
    [[ "$output" == *"profile: minimal"* ]]
    [ ! -e "$HOME/.zshrc" ]
}

@test "invalid saved profiles stop installation and can be explicitly repaired" {
    platform Linux
    mkdir -p "$HOME/.config/dotfiles"
    for invalid in bogus ''; do
        printf '%s' "$invalid" >"$HOME/.config/dotfiles/profile"
        run "$DOTFILES_DIR/install.sh" --yes --skip-packages --skip-tpm --skip-api-keys --skip-hooks --no-clear
        [ "$status" -ne 0 ]
        [[ "$output" == *"Invalid install profile"* ]]
        [ ! -e "$HOME/.zshrc" ]
        [ "$(cat "$HOME/.config/dotfiles/profile")" = "$invalid" ]
    done
    install_profile --profile minimal
    [ "$(cat "$HOME/.config/dotfiles/profile")" = minimal ]
    [ -L "$HOME/.zshrc" ]
}

@test "installer rejects linked or nonregular profile state before touching HOME" {
    platform Linux
    printf 'minimal\n' >"$TEST_ROOT/sentinel"
    for kind in link dangling directory fifo linked-parent; do
        export HOME="$TEST_ROOT/$kind"
        local dir="$HOME/.config/dotfiles"
        mkdir -p "$dir"
        ln -s old-target "$HOME/.zshrc"
        case "$kind" in
            link) ln -s "$TEST_ROOT/sentinel" "$dir/profile" ;;
            dangling) ln -s "$TEST_ROOT/missing" "$dir/profile" ;;
            directory) mkdir "$dir/profile" ;;
            fifo) mkfifo "$dir/profile" ;;
            linked-parent)
                mv "$dir" "$TEST_ROOT/state"
                ln -s "$TEST_ROOT/state" "$dir"
                ;;
        esac
        for mode in saved explicit preview; do
            set -- --yes --skip-packages --skip-tpm --skip-api-keys --skip-hooks --no-clear
            if [ "$mode" != saved ]; then set -- "$@" --profile development; fi
            if [ "$mode" = preview ]; then set -- "$@" --plan; fi
            run "$DOTFILES_DIR/install.sh" "$@"
            [ "$status" -ne 0 ]
            [[ "$output" == *"Unsafe install profile path"* ]]
            [ "$(readlink "$HOME/.zshrc")" = old-target ]
            [ ! -e "$HOME/.dotfiles-backup" ]
            [ ! -L "$HOME/.config/mise" ]
            [ "$(cat "$TEST_ROOT/sentinel")" = minimal ]
            [ ! -e "$TEST_ROOT/missing" ]
        done
    done
}

@test "profile repair replaces the state file atomically under a redirected config root" {
    platform Linux
    mkdir -p "$TEST_ROOT/config/dotfiles"
    ln -s "$TEST_ROOT/config" "$HOME/.config"
    printf 'invalid\n' >"$TEST_ROOT/sentinel"
    ln "$TEST_ROOT/sentinel" "$HOME/.config/dotfiles/profile"
    install_profile --profile minimal
    [ "$(cat "$TEST_ROOT/sentinel")" = invalid ]
    [ "$(cat "$HOME/.config/dotfiles/profile")" = minimal ]
    [ "$(ls -A "$HOME/.config/dotfiles")" = profile ]
}
