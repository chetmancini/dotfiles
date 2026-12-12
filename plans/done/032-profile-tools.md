# 032 — Check tools selected by profile

Planned at `b49cf87` on 2026-12-11. P2 · M · medium risk · direction. Requires 017.

## Why this matters

A minimal installation should report missing tools that bootstrap was expected to supply.

bin/doctor:373 returns after git/zsh/tmux even though install.sh:354 installs gh and delta.

`bin/doctor:373` at the planning commit

```
[ "${DOTFILES_PROFILE:-desktop}" != minimal ] || return 0
```

## Scope and drift check

Only edit `bin/doctor`, `bin/lib/symlinks.sh`, `install.sh`, `tests/doctor.bats`, `tests/install-profiles.bats`, `bin/README.md`. Compare the original code with the working version before making changes.

```sh
git diff --stat b49cf87..HEAD -- bin/doctor bin/lib/symlinks.sh install.sh tests/doctor.bats tests/install-profiles.bats bin/README.md
```

Stop if changes beyond previously reviewed plans invalidate these assumptions, a fix requires other paths, or a check fails twice after a reasonable repair.

## Implementation and regression tests

1. Share the minimal mise tool list between installer and doctor with explicit Intel Mac package-to-command translation. Check mise, gh, delta and python3 for minimal and cumulative profiles. Preserve legacy behavior, strict versus soft failures and --skip-tools. Run `make shellcheck`.
2. Document and test with isolated commands for minimal, larger profiles and Intel Mac. Run bats tests/doctor.bats tests/install-profiles.bats. Keep platform package IDs distinct from executable names.

Use macOS Bash 3.2 compatible shell code and temporary fixtures like `setup_temp_home` in `tests/helpers.bash`. Keep live credentials, real home installs and network services out of tests.

## Verification and handoff

Each check above must exit zero. Finish with `git diff --check` and `make check`. Commit scoped changes on `advisor/dotfiles-improvements` with an imperative subject. Leave the index to the reviewer and keep the branch local.
