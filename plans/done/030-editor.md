# 030 — Select the editor after PATH setup

Planned at `b49cf87` on 2026-12-11. P3 · S · low risk · bug. Requires 017.

## Why this matters

An early lookup can leave EDITOR pointing at vi even when nvim is available after startup.

zsh/options.zsh:44 looks for nvim before PATH setup.

`zsh/options.zsh:44` at the planning commit

```
command -v nvim >/dev/null 2>&1 && export EDITOR="nvim"
```

## Scope and drift check

Only edit `zsh/options.zsh`, `zsh/aliases.zsh`, `tests/zsh-path.bats`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- zsh/options.zsh zsh/aliases.zsh tests/zsh-path.bats
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Select EDITOR alongside the vi alias in zsh/aliases.zsh:28 after mise. Preserve vi fallback and local overrides. Run `make zsh-check`.
2. Test nvim visible only after path construction and no nvim under isolated PATH. Run `bats tests/zsh-path.bats`.

## Maintenance

Avoid sourcing live .zshrc.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
